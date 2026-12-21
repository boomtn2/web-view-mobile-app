import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/exceptions.dart';
import '../../../core/network/network_status.dart';
import '../../../l10n/l10n.dart';
import '../../source/domain/book.dart';
import '../domain/chapter_repository.dart';
import '../domain/library_repository.dart';

enum DownloadStatus { queued, running, paused, networkPaused, done, error }

/// Một lượt tải các chương của một truyện.
class DownloadTask {
  const DownloadTask({
    required this.id,
    required this.bookUrl,
    required this.bookTitle,
    required this.chapters,
    this.status = DownloadStatus.queued,
    this.position = 0,
    this.failed = 0,
    this.error,
  });

  final int id;
  final String bookUrl;
  final String bookTitle;
  final List<ChapterRef> chapters;
  final DownloadStatus status;
  final int position;
  final int failed;
  final String? error;

  int get total => chapters.length;
  double get fraction => total == 0 ? 1 : position / total;
  bool get isActive => status == DownloadStatus.queued || status == DownloadStatus.running;

  DownloadTask copyWith({DownloadStatus? status, int? position, int? failed, String? error}) => DownloadTask(
    id: id,
    bookUrl: bookUrl,
    bookTitle: bookTitle,
    chapters: chapters,
    status: status ?? this.status,
    position: position ?? this.position,
    failed: failed ?? this.failed,
    error: error,
  );
}

class DownloadState {
  const DownloadState([this.tasks = const []]);

  final List<DownloadTask> tasks;

  bool get hasActive => tasks.any((t) => t.isActive || t.status == DownloadStatus.networkPaused);

  DownloadTask? taskFor(String bookUrl) => tasks.reversed.where((t) => t.bookUrl == bookUrl).firstOrNull;
}

/// Tải chương về máy để đọc offline. Tải lần lượt (WebView ngầm chỉ mở được
/// một trang một lúc), nghỉ giữa các chương để trang web không chặn. Đọc
/// truyện vẫn chen vào được giữa hai chương.
class DownloadCubit extends Cubit<DownloadState> {
  DownloadCubit(this._chapters, this._library, [this._network]) : super(const DownloadState()) {
    _networkSub = _network?.stream.listen(_onNetwork);
  }

  final ChapterRepository _chapters;
  final LibraryRepository _library;
  final NetworkCubit? _network;
  StreamSubscription<NetworkState>? _networkSub;
  int _nextId = 0;
  bool _running = false;
  int _generation = 0;

  DownloadTask? _task(int id) => state.tasks.where((t) => t.id == id).firstOrNull;

  void _update(DownloadTask t) {
    if (isClosed) return;
    emit(DownloadState([for (final x in state.tasks) x.id == t.id ? t : x]));
  }

  /// Thêm các chương chưa tải vào hàng đợi. Trả về số chương sẽ tải.
  int enqueue({required String bookUrl, required String bookTitle, required List<ChapterRef> chapters}) {
    final have = _library.books[bookUrl]?.downloaded ?? const <String>{};
    final queued = {
      for (final t in state.tasks)
        if (t.bookUrl == bookUrl && (t.isActive || t.status == DownloadStatus.networkPaused))
          ...t.chapters.skip(t.position).map((c) => c.url),
    };
    final seen = <String>{};
    final todo = [
      for (final c in chapters)
        if (!have.contains(c.url) && !queued.contains(c.url) && seen.add(c.url)) c,
    ];
    if (todo.isEmpty) return 0;
    final task = DownloadTask(id: _nextId++, bookUrl: bookUrl, bookTitle: bookTitle, chapters: todo);
    emit(DownloadState([...state.tasks, task]));
    unawaited(_run());
    return todo.length;
  }

  void pause(int id) {
    final t = _task(id);
    if (t != null && t.isActive) _update(t.copyWith(status: DownloadStatus.paused));
  }

  void resume(int id) {
    final t = _task(id);
    if (t == null || t.isActive || t.status == DownloadStatus.done) return;
    _update(t.copyWith(status: DownloadStatus.queued));
    unawaited(_run());
  }

  void cancel(int id) => emit(DownloadState([...state.tasks.where((t) => t.id != id)]));

  void clearFinished() => emit(DownloadState([...state.tasks.where((t) => t.status != DownloadStatus.done)]));

  /// Xoá các chương đã tải của một truyện.
  Future<void> deleteBook(String bookUrl) async {
    emit(DownloadState([...state.tasks.where((t) => t.bookUrl != bookUrl)]));
    final urls = _library.books[bookUrl]?.downloaded.toList() ?? const [];
    await _chapters.deleteOffline(urls);
    _library.unmarkDownloaded(bookUrl, urls);
  }

  Future<void> _run() async {
    if (_running) return;
    _running = true;
    try {
      while (!isClosed) {
        final next = state.tasks.where((t) => t.status == DownloadStatus.queued).firstOrNull;
        if (next == null) break;
        await _runTask(next.id);
      }
    } finally {
      _running = false;
    }
  }

  Future<void> _runTask(int id) async {
    final generation = _generation;
    var t = _task(id);
    if (t == null) return;
    _update(t = t.copyWith(status: DownloadStatus.running));
    while (true) {
      t = _task(id);
      // Bị tạm dừng hoặc huỷ trong lúc tải chương trước.
      if (t == null || t.status != DownloadStatus.running) return;
      if (generation != _generation || _network?.state.offline == true) {
        _pauseNetwork(id);
        return;
      }
      if (t.position >= t.total) break;
      final c = t.chapters[t.position];
      var failed = t.failed;
      try {
        if (!await _chapters.isDownloaded(c.url)) {
          await _chapters.saveOffline(await _fetchWithRetry(c.url));
        }
        _library.markDownloaded(t.bookUrl, t.bookTitle, c.url);
      } on LoginRequiredException catch (e) {
        return _stop(id, e.message);
      } on ChallengeRequiredException catch (e) {
        return _stop(id, tr.downloadNeedsVerify(e.message));
      } catch (e) {
        if (isNetworkException(e) || _network?.state.offline == true) {
          _pauseNetwork(id);
          return;
        }
        failed++;
      }
      final now = _task(id);
      if (now == null) return;
      _update(now.copyWith(position: now.position + 1, failed: failed));
    }
    _update(t.copyWith(status: DownloadStatus.done));
  }

  Future<ChapterContent> _fetchWithRetry(String url) async {
    try {
      return await _chapters.fetchRemote(url);
    } on LoginRequiredException {
      rethrow;
    } on ChallengeRequiredException {
      rethrow;
    } catch (_) {
      await Future<void>.delayed(const Duration(seconds: 4));
      return _chapters.fetchRemote(url);
    }
  }

  void _stop(int id, String message) {
    final t = _task(id);
    if (t != null) _update(t.copyWith(status: DownloadStatus.error, error: message));
  }

  void _pauseNetwork(int id) {
    final t = _task(id);
    if (t != null && (t.status == DownloadStatus.running || t.status == DownloadStatus.queued)) {
      _update(t.copyWith(status: DownloadStatus.networkPaused, error: tr.webOfflineMessage));
    }
  }

  void _onNetwork(NetworkState network) {
    if (network.offline) {
      _generation++;
      for (final t in state.tasks) {
        if (t.status == DownloadStatus.queued || t.status == DownloadStatus.running) {
          _update(t.copyWith(status: DownloadStatus.networkPaused, error: tr.webOfflineMessage));
        }
      }
      return;
    }
    if (network.connection != NetworkConnection.online) return;
    var changed = false;
    final tasks = <DownloadTask>[];
    for (final t in state.tasks) {
      if (t.status == DownloadStatus.networkPaused) {
        changed = true;
        tasks.add(t.copyWith(status: DownloadStatus.queued, error: null));
      } else {
        tasks.add(t);
      }
    }
    if (changed) emit(DownloadState(tasks));
    if (changed) unawaited(_run());
  }

  @override
  Future<void> close() async {
    _generation++;
    await _networkSub?.cancel();
    return super.close();
  }
}
