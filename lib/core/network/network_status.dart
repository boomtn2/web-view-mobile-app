import 'dart:async';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';

enum NetworkConnection { unknown, online, offline }

class NetworkState {
  const NetworkState([this.connection = NetworkConnection.unknown]);

  final NetworkConnection connection;

  /// Khi chưa kiểm tra xong, cho phép tác vụ bắt đầu; chỉ chặn ở offline.
  bool get online => connection != NetworkConnection.offline;
  bool get offline => connection == NetworkConnection.offline;
}

/// Theo dõi khả năng ra Internet. Không dùng trạng thái Wi-Fi vì Wi-Fi vẫn có
/// thể đang kết nối nhưng không có đường ra mạng.
class NetworkCubit extends Cubit<NetworkState> {
  NetworkCubit({Future<bool> Function()? probe}) : _probe = probe ?? _probeInternet, super(const NetworkState()) {
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => check());
    unawaited(check());
  }

  final Future<bool> Function() _probe;
  Timer? _timer;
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
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }

  static Future<bool> _probeInternet() async {
    final result = await InternetAddress.lookup('www.google.com').timeout(const Duration(seconds: 2));
    return result.isNotEmpty;
  }
}
