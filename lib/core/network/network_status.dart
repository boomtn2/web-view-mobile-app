import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum NetworkConnection { unknown, online, offline }

class NetworkState {
  const NetworkState([this.connection = NetworkConnection.unknown]);

  final NetworkConnection connection;

  /// Khi chưa kiểm tra xong, cho phép tác vụ bắt đầu; chỉ chặn ở offline.
  bool get online => connection != NetworkConnection.offline;
  bool get offline => connection == NetworkConnection.offline;
}

/// Tủ sách cần trạng thái offline. Nghe thay đổi từ hệ điều hành thay vì
/// đánh thức app mỗi 3 giây để tra DNS.
class NetworkCubit extends Cubit<NetworkState> {
  NetworkCubit({Future<bool> Function()? probe, Stream<bool>? changes})
    : _probe = probe ?? _probeInternet,
      super(const NetworkState()) {
    if (probe != null && changes == null) {
      unawaited(check());
      return;
    }
    final stream = changes ?? const EventChannel('webview/network').receiveBroadcastStream().cast<bool>();
    _events = stream.distinct().listen((online) {
      _retry?.cancel();
      _set(online ? NetworkConnection.online : NetworkConnection.offline);
    }, onError: (Object _) => unawaited(check()));
  }

  final Future<bool> Function() _probe;
  StreamSubscription<bool>? _events;
  Timer? _retry;
  bool _checking = false;

  Future<void> check() async {
    if (_checking || isClosed) return;
    _checking = true;
    try {
      _set(await _probe() ? NetworkConnection.online : NetworkConnection.offline);
    } catch (_) {
      _set(NetworkConnection.offline);
    } finally {
      _checking = false;
      if (!isClosed && state.offline) {
        _retry?.cancel();
        _retry = Timer(const Duration(seconds: 5), check);
      }
    }
  }

  void _set(NetworkConnection value) {
    if (isClosed || state.connection == value) return;
    emit(NetworkState(value));
  }

  Future<void> waitUntilOnline() async {
    if (state.online) return;
    await stream.firstWhere((s) => s.online);
  }

  @override
  Future<void> close() async {
    _retry?.cancel();
    await _events?.cancel();
    return super.close();
  }

  static Future<bool> _probeInternet() async {
    final result = await InternetAddress.lookup('www.google.com').timeout(const Duration(seconds: 2));
    return result.isNotEmpty;
  }
}
