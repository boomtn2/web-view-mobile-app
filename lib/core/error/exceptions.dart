import 'dart:async';
import 'dart:io';

import '../../l10n/l10n.dart';

/// Lỗi khi lấy dữ liệu từ một nguồn truyện.
class SourceException implements Exception {
  const SourceException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Mất đường truyền Internet; tác vụ có thể tự chạy lại khi mạng trở lại.
class NetworkUnavailableException extends SourceException {
  NetworkUnavailableException([String? detail]) : super(detail ?? tr.webOfflineMessage);
}

bool isNetworkException(Object error) =>
    error is NetworkUnavailableException ||
    error is SocketException ||
    error is HttpException ||
    error is TimeoutException;

/// Trang yêu cầu đăng nhập; mở [url] trong trình duyệt để đăng nhập.
class LoginRequiredException extends SourceException {
  LoginRequiredException(this.url) : super(tr.errLoginRequired);
  final String url;
}

/// Trang đang bắt xác minh trình duyệt (Cloudflare) mà không tự qua được;
/// mở [url] trong trình duyệt để người dùng tự xác minh.
class ChallengeRequiredException extends SourceException {
  ChallengeRequiredException(this.url) : super(tr.errChallengeRequired);
  final String url;
}
