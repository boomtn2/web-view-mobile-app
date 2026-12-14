import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'ort_api.dart';
import 'spm_tokenizer.dart';

/// Máy dịch MarianMT (HachimiMT zh→vi) chạy bằng ONNX Runtime, đồng bộ: dùng trong isolate riêng.
///
/// Thư mục model gồm `encoder_model.onnx`, `decoder_model_merged.onnx` (xuất bằng optimum, đã lượng tử
/// int8), `source.spm`, `vocab.json`.
///
/// Giải mã beam search tái hiện đúng `generate()` của transformers 4.57 với cấu hình đã kiểm thử:
/// 4 beam, early_stopping, no_repeat_ngram_size 2, repetition_penalty 1.2, tối đa 300 token. Kết quả
/// khớp từng token với bản Python (test/offline_translate_test.dart).
class MarianTranslator {
  MarianTranslator._(this._ort, this._encoder, this._decoder, this._tokenizer, this._vocab, this._pieces);

  factory MarianTranslator.load(OrtApi ort, String dir, {int threads = 4}) {
    final tokenizer = SpmTokenizer.fromBytes(File('$dir/source.spm').readAsBytesSync());
    final vocab = (jsonDecode(File('$dir/vocab.json').readAsStringSync()) as Map<String, dynamic>).cast<String, int>();
    final pieces = List<String>.filled(vocab.values.reduce(math.max) + 1, '');
    vocab.forEach((piece, id) => pieces[id] = piece);
    final encoder = ort.load('$dir/encoder_model.onnx', threads: threads);
    final decoder = ort.load('$dir/decoder_model_merged.onnx', threads: threads);
    return MarianTranslator._(ort, encoder, decoder, tokenizer, vocab, pieces);
  }

  static const padId = 0;
  static const eosId = 2;
  static const unkId = 3;
  static const decoderStartId = 0;

  /// Độ dài tối đa của câu vào (giới hạn vị trí của model là 512).
  static const maxInputTokens = 510;

  static const _layers = 2;
  static const _heads = 8;
  static const _headDim = 64;
  static const _hidden = 512;

  final OrtApi _ort;
  final OrtSession _encoder;
  final OrtSession _decoder;
  final SpmTokenizer _tokenizer;
  final Map<String, int> _vocab;
  final List<String> _pieces;

  int get vocabSize => _pieces.length;

  /// Mã hoá như MarianTokenizer: tách SentencePiece, tra vocab.json, thêm `</s>`.
  List<int> encode(String text) => [for (final p in _tokenizer.encode(text)) _vocab[p] ?? unkId, eosId];

  /// Giải mã, bỏ các token đặc biệt.
  String decode(List<int> ids) => SpmTokenizer.decode([
    for (final id in ids)
      if (id != padId && id != eosId && id != unkId) _pieces[id],
  ]);

  /// Dịch một đoạn văn (nên ngắn hơn [maxInputTokens] token).
  String translate(String text, {int beams = 4, int maxNewTokens = 300}) =>
      decode(generate(encode(text), beams: beams, maxNewTokens: maxNewTokens));

  /// Sinh chuỗi id đầu ra (gồm token bắt đầu 0 và `</s>`) cho [inputIds].
  List<int> generate(
    List<int> inputIds, {
    int beams = 4,
    int maxNewTokens = 300,
    double repetitionPenalty = 1.2,
    int noRepeatNgram = 2,
  }) {
    if (inputIds.length > maxInputTokens) {
      inputIds = [...inputIds.sublist(0, maxInputTokens - 1), eosId];
    }
    final srcLen = inputIds.length;
    final maxLength = 1 + maxNewTokens;
    final vocab = vocabSize;
    final toRelease = <OrtTensor>[];
    OrtTensor keep(OrtTensor t) {
      toRelease.add(t);
      return t;
    }

    try {
      // Encoder một lần (batch 1), rồi nhân bản cho các beam.
      final ids = keep(_ort.tensor(Int64List.fromList(inputIds), [1, srcLen]));
      final mask1 = keep(_ort.tensor(Int64List(srcLen)..fillRange(0, srcLen, 1), [1, srcLen]));
      final hidden = keep(_encoder.run({'input_ids': ids, 'attention_mask': mask1}, ['last_hidden_state']).single);
      final h1 = hidden.floats(srcLen * _hidden);
      final hb = Float32List(beams * srcLen * _hidden);
      for (var b = 0; b < beams; b++) {
        hb.setAll(b * h1.length, h1);
      }
      final encHidden = keep(_ort.tensor(hb, [beams, srcLen, _hidden]));
      final encMask = keep(_ort.tensor(Int64List(beams * srcLen)..fillRange(0, beams * srcLen, 1), [beams, srcLen]));

      final outNames = ['logits'];
      for (var l = 0; l < _layers; l++) {
        outNames.addAll([
          'present.$l.decoder.key',
          'present.$l.decoder.value',
          'present.$l.encoder.key',
          'present.$l.encoder.value',
        ]);
      }

      // Trạng thái beam search (theo GenerationMixin._beam_search).
      final topK = 2 * beams;
      var running = [
        for (var b = 0; b < beams; b++) <int>[decoderStartId],
      ];
      var runningScores = [for (var b = 0; b < beams; b++) b == 0 ? 0.0 : -1e9];
      var finished = [
        for (var b = 0; b < beams; b++) <int>[decoderStartId],
      ];
      var finishedScores = List<double>.filled(beams, -1e9);
      var finishedFlags = List<bool>.filled(beams, false);

      // Cache KV của self-attention: [layer][key/value] → [beams, heads, len, headDim].
      var selfKv = [
        for (var l = 0; l < _layers; l++) [Float32List(0), Float32List(0)],
      ];
      List<OrtTensor>? crossKv; // [layer*2 + 0/1], giống nhau giữa các beam nên không cần sắp lại.
      final empty = keep(_ort.tensor(Float32List(0), [beams, _heads, 0, _headDim]));
      final noCache = keep(_ort.tensor(Uint8List.fromList([0]), [1]));
      final useCache = keep(_ort.tensor(Uint8List.fromList([1]), [1]));

      var curLen = 1;
      final logProbs = Float64List(vocab);
      while (true) {
        // Một bước decoder cho token cuối của mỗi beam.
        final step = <OrtTensor>[];
        final inputs = <String, OrtTensor>{
          'encoder_attention_mask': encMask,
          'encoder_hidden_states': encHidden,
          'use_cache_branch': crossKv == null ? noCache : useCache,
        };
        final lastIds = Int64List.fromList([for (final s in running) s.last]);
        final idTensor = _ort.tensor(lastIds, [beams, 1]);
        step.add(idTensor);
        inputs['input_ids'] = idTensor;
        for (var l = 0; l < _layers; l++) {
          final past = curLen - 1;
          for (var kv = 0; kv < 2; kv++) {
            final name = kv == 0 ? 'key' : 'value';
            inputs['past_key_values.$l.decoder.$name'] = past == 0
                ? empty
                : (step..add(_ort.tensor(selfKv[l][kv], [beams, _heads, past, _headDim]))).last;
            inputs['past_key_values.$l.encoder.$name'] = crossKv?[l * 2 + kv] ?? empty;
          }
        }
        final outs = _decoder.run(inputs, outNames);
        for (final t in step) {
          t.release();
        }
        final logits = outs[0].floats(beams * vocab);
        final presentSelf = [
          for (var l = 0; l < _layers; l++)
            [
              Float32List.fromList(outs[1 + l * 4].floats(beams * _heads * curLen * _headDim)),
              Float32List.fromList(outs[2 + l * 4].floats(beams * _heads * curLen * _headDim)),
            ],
        ];
        // Giữ K/V cross-attention của bước đầu cho cả quá trình; còn lại giải phóng cuối bước.
        final free = [...outs];
        if (crossKv == null) {
          crossKv = [
            for (var l = 0; l < _layers; l++) ...[outs[3 + l * 4], outs[4 + l * 4]],
          ];
          toRelease.addAll(crossKv);
          free.removeWhere(crossKv.contains);
        }

        // Điểm cho mọi phần nối tiếp: log_softmax → các bộ xử lý → cộng điểm tích luỹ.
        final candScores = <double>[];
        final candIndex = <int>[];
        final best = _TopK(topK);
        for (var b = 0; b < beams; b++) {
          final row = logits.buffer.asFloat32List(logits.offsetInBytes + b * vocab * 4, vocab);
          _logSoftmax(row, logProbs);
          final seq = running[b];
          // Phạt lặp (trên log-prob, toàn bộ chuỗi kể cả token bắt đầu).
          for (final t in seq.toSet()) {
            final s = logProbs[t];
            logProbs[t] = s < 0 ? s * repetitionPenalty : s / repetitionPenalty;
          }
          // Cấm lặp n-gram.
          if (curLen + 1 >= noRepeatNgram) {
            final prefix = seq.sublist(curLen - noRepeatNgram + 1);
            for (var i = 0; i + noRepeatNgram <= curLen; i++) {
              var same = true;
              for (var j = 0; j < noRepeatNgram - 1; j++) {
                if (seq[i + j] != prefix[j]) {
                  same = false;
                  break;
                }
              }
              if (same) logProbs[seq[i + noRepeatNgram - 1]] = double.negativeInfinity;
            }
          }
          // Buộc `</s>` ở vị trí cuối.
          if (curLen == maxLength - 1) {
            logProbs.fillRange(0, vocab, double.negativeInfinity);
            logProbs[eosId] = 0;
          }
          final base = runningScores[b];
          for (var t = 0; t < vocab; t++) {
            best.offer(logProbs[t] + base, b * vocab + t);
          }
        }
        best.collect(candScores, candIndex);
        for (final t in free) {
          t.release();
        }

        final candSeqs = [
          for (final idx in candIndex) [...running[idx ~/ vocab], idx % vocab],
        ];
        final hits = [for (final s in candSeqs) s.last == eosId || curLen + 1 >= maxLength];

        // Beam còn chạy: top [beams] trong các ứng viên chưa dừng.
        final order = List<int>.generate(topK, (i) => i)
          ..sort((a, b) {
            final c = (candScores[b] + (hits[b] ? -1e9 : 0)).compareTo(candScores[a] + (hits[a] ? -1e9 : 0));
            return c != 0 ? c : a.compareTo(b);
          });
        final next = order.take(beams).toList();
        final sources = [for (final i in next) candIndex[i] ~/ vocab];
        final nextRunning = [for (final i in next) candSeqs[i]];
        final nextScores = [for (final i in next) candScores[i] + (hits[i] ? -1e9 : 0)];

        // Cập nhật các câu đã xong (chỉ xét [beams] ứng viên đầu).
        final allFull = finishedFlags.every((f) => f);
        final mSeqs = [...finished];
        final mScores = [...finishedScores];
        final mFlags = [...finishedFlags];
        for (var i = 0; i < topK; i++) {
          final done = hits[i] && i < beams;
          var s = candScores[i] / curLen;
          if (allFull) s -= 1e9;
          if (!done) s -= 1e9;
          mSeqs.add(candSeqs[i]);
          mScores.add(s);
          mFlags.add(done);
        }
        final mOrder = List<int>.generate(mScores.length, (i) => i)
          ..sort((a, b) {
            final c = mScores[b].compareTo(mScores[a]);
            return c != 0 ? c : a.compareTo(b);
          });
        finished = [for (final i in mOrder.take(beams)) mSeqs[i]];
        finishedScores = [for (final i in mOrder.take(beams)) mScores[i]];
        finishedFlags = [for (final i in mOrder.take(beams)) mFlags[i]];

        running = nextRunning;
        runningScores = nextScores;
        selfKv = [
          for (var l = 0; l < _layers; l++)
            [for (var kv = 0; kv < 2; kv++) _gatherBeams(presentSelf[l][kv], sources, curLen)],
        ];
        curLen++;

        if (finishedFlags.every((f) => f) || hits.every((h) => h)) break;
      }
      return finished.first;
    } finally {
      for (final t in toRelease) {
        t.release();
      }
    }
  }

  static Float32List _gatherBeams(Float32List src, List<int> sources, int len) {
    final per = _heads * len * _headDim;
    final out = Float32List(sources.length * per);
    for (var b = 0; b < sources.length; b++) {
      out.setRange(b * per, (b + 1) * per, src, sources[b] * per);
    }
    return out;
  }

  static void _logSoftmax(Float32List x, Float64List out) {
    var max = double.negativeInfinity;
    for (final v in x) {
      if (v > max) max = v;
    }
    var sum = 0.0;
    for (final v in x) {
      sum += math.exp(v - max);
    }
    final lse = max + math.log(sum);
    for (var i = 0; i < x.length; i++) {
      out[i] = x[i] - lse;
    }
  }

  void close() {
    _encoder.release();
    _decoder.release();
  }
}

/// Giữ k cặp (điểm, chỉ số) lớn nhất; hoà điểm thì ưu tiên chỉ số nhỏ (như torch.topk trên CPU).
class _TopK {
  _TopK(this.k) : _scores = List.filled(k, double.negativeInfinity), _idx = List.filled(k, 1 << 62);

  final int k;
  final List<double> _scores;
  final List<int> _idx;
  int _n = 0;

  void offer(double score, int index) {
    if (_n == k && !(score > _scores[k - 1])) return;
    var i = _n < k ? _n++ : k - 1;
    while (i > 0 && score > _scores[i - 1]) {
      _scores[i] = _scores[i - 1];
      _idx[i] = _idx[i - 1];
      i--;
    }
    _scores[i] = score;
    _idx[i] = index;
  }

  void collect(List<double> scores, List<int> indices) {
    scores.addAll(_scores.take(_n));
    indices.addAll(_idx.take(_n));
  }
}
