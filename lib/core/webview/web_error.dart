import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';

/// Lỗi tải trang, diễn đạt cho người dùng: chuyện gì xảy ra, nên làm gì.
class WebLoadError {
  const WebLoadError({
    required this.icon,
    required this.title,
    required this.message,
    this.detail,
    this.canRetry = true,
    this.maybeOffline = false,
  });

  final IconData icon;

  /// Một dòng ngắn: chuyện gì xảy ra.
  final String title;

  /// Nguyên nhân thường gặp và cách xử lý.
  final String message;

  /// Mã lỗi kỹ thuật, để báo lỗi hoặc tra cứu.
  final String? detail;
  final bool canRetry;

  /// Android báo mất mạng giống hệt lỗi tên miền/kết nối: cần [resolveOffline].
  final bool maybeOffline;

  static WebLoadError get offline =>
      WebLoadError(icon: Icons.wifi_off_rounded, title: tr.webOfflineTitle, message: tr.webOfflineMessage);

  /// Nếu lỗi có thể do mất mạng, thử phân giải một tên miền lớn (tối đa 2
  /// giây) để phân biệt. Chỉ chạy khi đã có lỗi nên không ảnh hưởng tốc độ.
  Future<WebLoadError> resolveOffline() async {
    if (!maybeOffline) return this;
    try {
      final r = await InternetAddress.lookup('www.google.com').timeout(const Duration(seconds: 2));
      if (r.isNotEmpty) return this;
    } catch (_) {}
    return WebLoadError(icon: offline.icon, title: offline.title, message: offline.message, detail: detail);
  }

  /// Lỗi mạng khi tải trang chính. Trả về null nếu không phải lỗi thật
  /// (người dùng chuyển trang giữa chừng, ứng dụng tự chặn điều hướng...).
  static WebLoadError? fromResourceError(WebResourceError error) {
    final type = error.type;
    final desc = error.description;
    final detail = desc.isEmpty ? type.toString() : desc;

    if (type == WebResourceErrorType.CANCELLED ||
        desc.contains('ERR_ABORTED') ||
        desc.contains('ERR_BLOCKED_BY_CLIENT') ||
        desc.contains('Frame load interrupted')) {
      return null;
    }

    // Android báo mất mạng là HOST_LOOKUP kèm mô tả ERR_INTERNET_DISCONNECTED.
    if (_isOffline(type, desc)) {
      return WebLoadError(
        icon: Icons.wifi_off_rounded,
        title: tr.webOfflineTitle,
        message: tr.webOfflineMessage,
        detail: detail,
      );
    }
    if (type == WebResourceErrorType.HOST_LOOKUP || desc.contains('ERR_NAME_NOT_RESOLVED')) {
      return WebLoadError(
        icon: Icons.travel_explore_rounded,
        title: tr.webNotFoundTitle,
        message: tr.webNotFoundMessage,
        detail: detail,
        maybeOffline: true,
      );
    }
    if (type == WebResourceErrorType.TIMEOUT || desc.contains('TIMED_OUT')) {
      return WebLoadError(
        icon: Icons.hourglass_bottom_rounded,
        title: tr.webTimeoutTitle,
        message: tr.webTimeoutMessage,
        detail: detail,
        maybeOffline: true,
      );
    }
    if (_isSsl(type, desc)) {
      return WebLoadError(
        icon: Icons.gpp_bad_outlined,
        title: tr.webSslTitle,
        message: tr.webSslMessage,
        detail: detail,
      );
    }
    if (type == WebResourceErrorType.TOO_MANY_REDIRECTS || type == WebResourceErrorType.REDIRECT_FAILED) {
      return WebLoadError(
        icon: Icons.sync_problem_rounded,
        title: tr.webRedirectTitle,
        message: tr.webRedirectMessage,
        detail: detail,
      );
    }
    if (type == WebResourceErrorType.UNSAFE_RESOURCE) {
      return WebLoadError(
        icon: Icons.dangerous_outlined,
        title: tr.webUnsafeTitle,
        message: tr.webUnsafeMessage,
        detail: detail,
        canRetry: false,
      );
    }
    if (type == WebResourceErrorType.BAD_URL || type == WebResourceErrorType.UNSUPPORTED_SCHEME) {
      return WebLoadError(
        icon: Icons.link_off_rounded,
        title: tr.webBadUrlTitle,
        message: tr.webBadUrlMessage,
        detail: detail,
        canRetry: false,
      );
    }
    if (type == WebResourceErrorType.TOO_MANY_REQUESTS) return http(429);
    if (type == WebResourceErrorType.CANNOT_CONNECT_TO_HOST ||
        type == WebResourceErrorType.SERVER_UNREACHABLE ||
        type == WebResourceErrorType.CONNECTION_ABORTED ||
        type == WebResourceErrorType.RESET ||
        desc.contains('ERR_CONNECTION')) {
      return WebLoadError(
        icon: Icons.cloud_off_rounded,
        title: tr.webConnectTitle,
        message: tr.webConnectMessage,
        detail: detail,
        maybeOffline: true,
      );
    }
    return WebLoadError(
      icon: Icons.error_outline_rounded,
      title: tr.webGenericTitle,
      message: tr.webGenericMessage,
      detail: detail,
    );
  }

  /// Máy chủ trả về mã lỗi HTTP cho trang chính.
  static WebLoadError http(int code, [String? reason]) {
    final detail = 'HTTP $code${reason == null || reason.isEmpty ? '' : ' $reason'}';
    return switch (code) {
      401 || 403 => WebLoadError(
        icon: Icons.block_rounded,
        title: tr.webForbiddenTitle(code),
        message: tr.webForbiddenMessage,
        detail: detail,
      ),
      404 || 410 => WebLoadError(
        icon: Icons.search_off_rounded,
        title: tr.webPageNotFoundTitle(code),
        message: tr.webPageNotFoundMessage,
        detail: detail,
      ),
      429 => WebLoadError(
        icon: Icons.speed_rounded,
        title: tr.webTooManyTitle,
        message: tr.webTooManyMessage,
        detail: detail,
      ),
      >= 500 => WebLoadError(
        icon: Icons.dns_outlined,
        title: tr.webServerTitle(code),
        message: tr.webServerMessage,
        detail: detail,
      ),
      _ => WebLoadError(
        icon: Icons.error_outline_rounded,
        title: tr.webHttpErrorTitle(code),
        message: tr.webHttpErrorMessage,
        detail: detail,
      ),
    };
  }

  /// Tiến trình hiển thị trang bị hệ thống dừng (thiếu bộ nhớ hoặc lỗi).
  static WebLoadError get crashed =>
      WebLoadError(icon: Icons.memory_rounded, title: tr.webCrashTitle, message: tr.webCrashMessage);

  /// Câu ngắn gọn cho thông báo lỗi dạng chữ (WebView ngầm).
  String get summary => '$title. $message';

  static bool _isOffline(WebResourceErrorType type, String desc) =>
      type == WebResourceErrorType.NOT_CONNECTED_TO_INTERNET ||
      type == WebResourceErrorType.NETWORK_CONNECTION_LOST ||
      type == WebResourceErrorType.INTERNATIONAL_ROAMING_OFF ||
      type == WebResourceErrorType.DATA_NOT_ALLOWED ||
      desc.contains('INTERNET_DISCONNECTED') ||
      desc.contains('ERR_ADDRESS_UNREACHABLE') ||
      desc.contains('ERR_NETWORK_CHANGED');

  static bool _isSsl(WebResourceErrorType type, String desc) =>
      type == WebResourceErrorType.FAILED_SSL_HANDSHAKE ||
      type == WebResourceErrorType.SECURE_CONNECTION_FAILED ||
      type == WebResourceErrorType.SERVER_CERTIFICATE_BAD_IDENTITY ||
      type == WebResourceErrorType.SERVER_CERTIFICATE_HAS_BAD_DATE ||
      type == WebResourceErrorType.SERVER_CERTIFICATE_HAS_UNKNOWN_ROOT ||
      type == WebResourceErrorType.SERVER_CERTIFICATE_NOT_YET_VALID ||
      type == WebResourceErrorType.SERVER_CERTIFICATE_REVOKED ||
      type == WebResourceErrorType.SERVER_CERTIFICATE_UNTRUSTED ||
      type == WebResourceErrorType.TLS_CERTIFICATE_GENERIC_ERROR ||
      desc.contains('ERR_CERT') ||
      desc.contains('ERR_SSL');
}
