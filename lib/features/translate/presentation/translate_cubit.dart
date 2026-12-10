import 'package:flutter_bloc/flutter_bloc.dart';

import '../../source/domain/book.dart';
import '../data/translator.dart';
import '../../../l10n/l10n.dart';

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
  TranslateCubit(this._translator, {bool enabled = false}) : super(TranslateState(enabled: enabled));

  /// Máy dịch hiện tại (đọc lại mỗi lần dịch, vì người dùng có thể đổi).
  final ChapterTranslator Function() _translator;

  static const _progressInterval = Duration(milliseconds: 500);

  /// Tăng mỗi lần bắt đầu/huỷ: lượt dịch cũ thấy khác số thì tự dừng.
  int _gen = 0;

  void setEnabled(bool on) {
    _gen++;
    emit(
      on
          ? state.copyWith(enabled: true)
          : const TranslateState().copyWith(enabled: false, showOriginal: state.showOriginal),
    );
  }

  /// Bỏ kết quả của chương trước (khi mở chương mới).
  void reset() {
    _gen++;
    emit(state.copyWith(clearResult: true));
  }

  void toggleOriginal() => emit(state.copyWith(showOriginal: !state.showOriginal));
  void setPanelOpen(bool open) => emit(state.copyWith(panelOpen: open));

  void cancel() {
    _gen++;
    emit(state.copyWith(clearResult: true, error: TranslateException(tr.translationCancelled)));
  }

  Future<void> translate(ChapterContent chapter, String language, {bool force = false}) async {
    final gen = ++_gen;
    final translator = _translator();
    if (force) translator.forget(chapter.url);
    final cached = translator.cached(chapter.url);
    emit(state.copyWith(clearResult: true, translated: cached, showOriginal: false));
    if (cached != null) return;

    bool stale() => isClosed || gen != _gen;
    var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);
    try {
      final result = await translator.translateChapter(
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
      );
      if (!stale()) emit(state.copyWith(translated: result));
    } catch (e) {
      if (!stale()) emit(state.copyWith(error: e));
    }
  }
}
