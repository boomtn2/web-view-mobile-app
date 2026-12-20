import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../l10n/l10n.dart';
import '../../source/domain/book.dart';
import '../data/mirai_activity.dart';
import '../data/saved_translation.dart';
import '../data/translator.dart';

class TranslateState {
  const TranslateState({
    this.enabled = false,
    this.showOriginal = false,
    this.panelOpen = false,
    this.translated,
    this.progress,
    this.error,
  });

  final bool enabled;
  final bool showOriginal;

  /// Khung ChatGPT đang mở rộng (để đăng nhập / xem nó làm việc).
  final bool panelOpen;
  final List<String>? translated;
  final TranslationProgress? progress;
  final Object? error;

  bool get busy => enabled && translated == null && error == null;

  /// Đang hiện bản dịch (đầy đủ hoặc đang dịch dở) thay cho bản gốc.
  bool get showingTranslation {
    final t = translated ?? progress?.paragraphs;
    return enabled && !showOriginal && t != null && t.isNotEmpty;
  }

  /// Đang hiện bản dịch dở: chữ còn được thêm vào cuối chương.
  bool get streaming => showingTranslation && translated == null && error == null;

  /// Đoạn văn để hiển thị: bản dịch (kể cả đang dịch dở) hoặc bản gốc.
  List<String> paragraphsFor(ChapterContent chapter) {
    final t = translated ?? progress?.paragraphs;
    return enabled && !showOriginal && t != null && t.isNotEmpty ? t : chapter.paragraphs;
  }

  TranslateState copyWith({
    bool? enabled,
    bool? showOriginal,
    bool? panelOpen,
    List<String>? translated,
    TranslationProgress? progress,
    Object? error,
    bool clearResult = false,
  }) => TranslateState(
    enabled: enabled ?? this.enabled,
    showOriginal: showOriginal ?? this.showOriginal,
    panelOpen: panelOpen ?? this.panelOpen,
    translated: clearResult ? null : (translated ?? this.translated),
    progress: clearResult ? null : (progress ?? this.progress),
    error: clearResult ? null : (error ?? this.error),
  );
}

/// Dịch chương bằng máy dịch đang chọn (Codex Host hoặc ChatGPT web).
class TranslateCubit extends Cubit<TranslateState> {
  TranslateCubit(this._translator, {bool enabled = false, this.cacheId}) : super(TranslateState(enabled: enabled));

  final String Function()? cacheId;
  TranslateCubit fork() => TranslateCubit(_translator, enabled: true, cacheId: cacheId);
  bool _running = false;
  bool get running => _running && !isClosed;

  /// Máy dịch hiện tại (đọc lại mỗi lần dịch, vì người dùng có thể đổi).
  final ChapterTranslator Function() _translator;

  static const _progressInterval = Duration(milliseconds: 500);

  /// Tăng mỗi lần bắt đầu/huỷ: lượt dịch cũ thấy khác số thì tự dừng.
  int _gen = 0;
  final mirai = MiraiActivity();

  @override
  Future<void> close() {
    mirai.dispose();
    return super.close();
  }

  void openSaved(List<String>? saved, {required bool enabled}) {
    mirai.reset();
    _running = false;
    _gen++;
    emit(TranslateState(enabled: enabled, translated: saved));
  }

  void setEnabled(bool on) {
    mirai.reset();
    _running = false;
    _gen++;
    emit(
      on
          ? state.copyWith(enabled: true)
          : const TranslateState().copyWith(enabled: false, showOriginal: state.showOriginal),
    );
  }

  /// Bỏ kết quả của chương trước (khi mở chương mới).
  void reset() {
    mirai.reset();
    _running = false;
    _gen++;
    emit(state.copyWith(clearResult: true));
  }

  void toggleOriginal() => emit(state.copyWith(showOriginal: !state.showOriginal));
  void setPanelOpen(bool open) => emit(state.copyWith(panelOpen: open));

  void cancel() {
    mirai.reset();
    _running = false;
    _gen++;
    emit(state.copyWith(clearResult: true, error: TranslateException(tr.translationCancelled)));
  }

  Future<void> translate(ChapterContent chapter, String language, {bool force = false}) async {
    mirai.reset();
    final gen = ++_gen;
    _running = true;
    final translator = _translator();
    if (force) translator.forget(chapter.url);
    final cached = cacheId == null ? translator.cached(chapter.url) : null;
    emit(state.copyWith(clearResult: true, translated: cached, showOriginal: false));
    if (cached != null) {
      _running = false;
      return;
    }

    bool stale() => isClosed || gen != _gen;
    var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);
    try {
      final id = cacheId?.call();
      if (id != null && !force) {
        final saved = await SavedTranslation.lookup(chapter, language: language, legacyId: id);
        if (stale()) return;
        if (saved?.text != null) {
          emit(state.copyWith(translated: saved!.text));
          return;
        }
        // A URL-only memory entry may belong to an earlier revision of the source.
        if (translator.cached(chapter.url) != null) translator.forget(chapter.url);
      }
      final result = await mirai.track(
        () => translator.translateChapter(
          chapter.url,
          chapter.paragraphs,
          language: language,
          onProgress: (p) {
            if (stale()) return;
            // Tối đa ~2 lần/giây: mỗi lần cập nhật là chia lại trang cả chương.
            final now = DateTime.now();
            if (state.progress != null && now.difference(lastEmit) < _progressInterval) return;
            lastEmit = now;
            emit(state.copyWith(progress: p));
          },
          isCancelled: stale,
        ),
      );
      if (stale()) return;
      if (result.isEmpty) throw TranslateException(tr.translateFailed);
      if (id != null) await SavedTranslation.save(chapter, result);
      if (!stale()) emit(state.copyWith(translated: result));
    } catch (e) {
      if (!stale()) emit(state.copyWith(error: e));
    } finally {
      if (gen == _gen) _running = false;
    }
  }
}
