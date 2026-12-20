import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/comic/domain/comic_image_mode.dart';
import 'package:webview/features/comic/domain/comic_layout.dart';
import 'package:webview/features/comic/domain/comic_text.dart';
import 'package:webview/features/comic/domain/comic_translate_mode.dart';
import 'package:webview/features/reader/domain/reader_settings.dart';

OcrLine line(double l, double t, double w, double h, String text, [double? c]) =>
    OcrLine(Rect.fromLTWH(l, t, w, h), text, confidence: c);

ComicBubble bubble(String id, String text) =>
    ComicBubble(id: id, box: const Rect.fromLTRB(0, 0, 0.1, 0.1), source: text);

void main() {
  test('Đọc hết từng ô ngang, đảo thứ tự ô khi đọc từ phải sang trái', () {
    final pixels = ByteData(200 * 100 * 4);
    for (var y = 0; y < 100; y++) {
      pixels.setUint8((y * 200 + 100) * 4 + 3, 255);
    }
    final groups = groupLines([
      line(15, 5, 65, 10, 'a'),
      line(115, 8, 65, 10, 'c'),
      line(10, 60, 60, 10, 'b'),
      line(120, 75, 60, 10, 'd'),
    ]);
    orderStrip(groups, pixels, 200, 100);
    expect(groups.map((g) => g.text).join(), 'abcd');
    orderStrip(groups, pixels, 200, 100, rtl: true);
    expect(groups.map((g) => g.text).join(), 'cdab');
  });

  group('cắt ảnh dài để OCR', () {
    test('trang bình thường: đọc cả ảnh', () {
      expect(ocrTiles(970, 1129), [const Rect.fromLTWH(0, 0, 970, 1129)]);
    });

    test('webtoon dài: đoạn gần vuông, chồng mép, phủ hết ảnh', () {
      final tiles = ocrTiles(800, 6000);
      expect(tiles.length, greaterThan(3));
      expect(tiles.first.top, 0);
      expect(tiles.last.bottom, 6000);
      for (var i = 1; i < tiles.length; i++) {
        expect(tiles[i].top, lessThan(tiles[i - 1].bottom), reason: 'chồng mép để chữ ở chỗ cắt không bị mất');
        expect(tiles[i].height, lessThanOrEqualTo(1200));
      }
    });

    test('dòng đọc trùng ở chỗ chồng mép: giữ bản đầy đủ', () {
      final merged = mergeTileLines([
        line(100, 1100, 300, 40, '你好世界'),
        line(100, 1100, 160, 40, '你好'), // bản bị cắt ở mép đoạn
        line(100, 1300, 300, 40, '再見'),
      ]);
      expect(merged.map((l) => l.text), unorderedEquals(['你好世界', '再見']));
    });
  });

  group('gộp dòng thành khung', () {
    test('các dòng sát nhau trong một bóng thoại gộp lại, theo thứ tự đọc; bóng khác tách riêng', () {
      final groups = groupLines([
        line(240, 300, 380, 40, '不小心吸收了一丝', 0.9),
        line(220, 250, 420, 40, '前阵子苏岐在修炼过程中', 0.95),
        line(250, 350, 360, 40, '九天银河水的仙气', 0.8),
        line(600, 900, 200, 40, '你是谁', 0.9),
      ]);
      expect(groups, hasLength(2));
      expect(groups.first.text, '前阵子苏岐在修炼过程中不小心吸收了一丝九天银河水的仙气');
      expect(groups.first.confidence, 0.8, reason: 'lấy độ tin cậy thấp nhất');
      expect(groups.first.box, const Rect.fromLTRB(220, 250, 640, 390));
      expect(groups.last.text, '你是谁');
    });

    test('chữ cỡ khác hẳn (tiêu đề to cạnh chữ nhỏ) không gộp', () {
      final groups = groupLines([line(100, 100, 400, 120, '第一話'), line(120, 230, 300, 30, '作者的話')]);
      expect(groups, hasLength(2));
    });

    test('chữ dọc (Nhật): đọc từ phải sang trái', () {
      final groups = groupLines([line(100, 100, 30, 200, 'いこう'), line(140, 100, 30, 200, 'さあ')]);
      expect(groups, hasLength(1));
      expect(groups.single.vertical, isTrue);
      expect(groups.single.text, 'さあいこう');
    });

    test('nối dòng chữ Latin có dấu cách, chữ Hán thì không', () {
      expect(joinLines(['HELLO', 'WORLD']), 'HELLO WORLD');
      expect(joinLines(['你好', '世界']), '你好世界');
    });
  });

  test('lọc chữ không cần dịch', () {
    for (final t in ['www.baozimh.com', '包子漫畫', '12', '...', 'A', '快看漫画独家', '']) {
      expect(isNoiseText(t), isTrue, reason: t);
    }
    for (final t in ['你好', '啊', 'NO WAY!']) {
      expect(isNoiseText(t), isFalse, reason: t);
    }
  });

  test('khung OCR kém tin cậy thì gửi ảnh cắt cho Codex đọc lại', () {
    expect(
      needsImageCheck(const TextGroup(Rect.fromLTWH(0, 0, 200, 40), '你好', confidence: 0.5), pageWidth: 970),
      isTrue,
    );
    expect(
      needsImageCheck(const TextGroup(Rect.fromLTWH(0, 0, 200, 40), '你好吗朋友', confidence: 0.95), pageWidth: 970),
      isFalse,
    );
    // Khung to mà chỉ đọc ra một chữ: chữ cách điệu / viết tay.
    expect(needsImageCheck(const TextGroup(Rect.fromLTWH(0, 0, 300, 300), '轟'), pageWidth: 970), isTrue);
    expect(needsImageCheck(const TextGroup(Rect.fromLTWH(0, 0, 30, 30), '啊'), pageWidth: 970), isFalse);
  });

  test('chia lượt dịch: lượt đầu nhỏ, giới hạn số ảnh mỗi lượt', () {
    final bubbles = [for (var i = 1; i <= 40; i++) bubble('$i.1', '这是第$i句话，内容比较长一些吧')];
    final batches = comicBatches(bubbles, firstChars: 50, maxChars: 200);
    expect(batches.first.length, lessThan(batches[1].length));
    expect(batches.expand((b) => b).map((b) => b.id), bubbles.map((b) => b.id), reason: 'giữ đủ và đúng thứ tự');

    final withImage = {for (final b in bubbles) b.id};
    expect(
      comicBatches(bubbles, withImage: withImage, maxImages: 4, maxChars: 99999).every((b) => b.length <= 4),
      isTrue,
    );
  });

  test('gom 500 ký tự giữ đúng thứ tự và không vượt giới hạn', () {
    final bubbles = [bubble('1', 'a' * 240), bubble('2', 'b' * 240), bubble('3', 'c' * 240)];
    final batches = comicBatches(bubbles, firstChars: 500, maxChars: 500);
    expect(batches, hasLength(2));
    expect(batches.first.map((b) => b.id), ['1', '2']);
    expect(batches.last.single.id, '3');
  });

  test('lưu chế độ dịch truyện tranh trong cài đặt', () {
    const settings = ReaderSettings(
      comicTranslateMode: ComicTranslateMode.fixed500,
      comicImageMode: ComicImageMode.fitPage,
      comicImageScale: 0.7,
    );
    final restored = ReaderSettings.fromJson(settings.toJson());
    expect(restored.comicTranslateMode, ComicTranslateMode.fixed500);
    expect(restored.comicImageMode, ComicImageMode.fitPage);
    expect(restored.comicImageScale, 0.7);
  });

  test('yêu cầu dịch có id, đánh dấu ảnh và bảng tên đã dùng', () {
    final prompt = buildComicPrompt(
      [bubble('1.1', '苏岐\n出山'), bubble('1.2', '你好')],
      sourceLanguage: 'zh',
      imageOf: {'1.2': 1},
      glossary: {'无关': 'Không liên quan', '苏岐': 'Tô Kỳ'},
    );
    expect(prompt, contains('tiếng Trung'));
    expect(prompt, contains('1.1\t苏岐 出山\n'));
    expect(prompt, contains('1.2\t你好 [ảnh 1]'));
    expect(prompt, isNot(contains('Không liên quan')));
    expect(prompt, contains('苏岐 = Tô Kỳ'));
  });

  test('đọc kết quả: bỏ dòng hỏng / đang viết dở, lấy cả tên riêng', () {
    final reply = parseComicReply(
      '```json\n'
      '{"id":"1.1","t":"Tô Kỳ xuống núi"}\n'
      'rác\n'
      '{"id":"1.2","t":""}\n'
      '{"term":"苏岐","vi":"Tô Kỳ"}\n'
      '{"id":"1.3","t":"đang vi',
    );
    expect(reply.translations, {'1.1': 'Tô Kỳ xuống núi', '1.2': ''});
    expect(reply.terms, {'苏岐': 'Tô Kỳ'});
  });

  test('lưu / đọc lại trang', () {
    const page = ComicPageText(
      url: 'u',
      width: 970,
      height: 757,
      bubbles: [
        ComicBubble(
          id: '1.1',
          box: Rect.fromLTRB(0.1, 0.2, 0.5, 0.6),
          source: '你好',
          confidence: 0.9,
          fill: 0xFFFFFFFF,
          busy: true,
          translation: 'Xin chào',
        ),
      ],
    );
    final back = ComicPageText.fromJson(page.toJson());
    expect(back.toJson(), page.toJson());
    expect(back.bubbles.single.translation, 'Xin chào');
    expect(back.bubbles.single.busy, isTrue);
  });
}
