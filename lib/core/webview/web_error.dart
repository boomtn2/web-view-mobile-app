import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';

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

  static const offline = WebLoadError(
    icon: Icons.wifi_off_rounded,
    title: 'Không có kết nối mạng',
    message: 'Kiểm tra Wi-Fi hoặc dữ liệu di động, rồi bấm Thử lại.',
  );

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
        title: 'Không có kết nối mạng',
        message: 'Kiểm tra Wi-Fi hoặc dữ liệu di động, rồi bấm Thử lại.',
        detail: detail,
      );
    }
    if (type == WebResourceErrorType.HOST_LOOKUP || desc.contains('ERR_NAME_NOT_RESOLVED')) {
      return WebLoadError(
        icon: Icons.travel_explore_rounded,
        title: 'Không tìm thấy trang web',
        message:
            'Địa chỉ có thể bị sai, trang đã đổi tên miền, hoặc nhà mạng đang chặn trang này. '
            'Nếu bị nhà mạng chặn, thử đổi DNS (ví dụ 1.1.1.1) hoặc dùng mạng khác.',
        detail: detail,
        maybeOffline: true,
      );
    }
    if (type == WebResourceErrorType.TIMEOUT || desc.contains('TIMED_OUT')) {
      return WebLoadError(
        icon: Icons.hourglass_bottom_rounded,
        title: 'Trang phản hồi quá lâu',
        message: 'Mạng đang chậm hoặc máy chủ của trang quá tải. Đợi một lát rồi thử lại.',
        detail: detail,
        maybeOffline: true,
      );
    }
    if (_isSsl(type, desc)) {
      return WebLoadError(
        icon: Icons.gpp_bad_outlined,
        title: 'Kết nối không an toàn',
        message:
            'Chứng chỉ bảo mật của trang không hợp lệ nên ứng dụng dừng tải để bảo vệ bạn. '
            'Kiểm tra ngày giờ trên máy có đúng không; nếu đang dùng Wi-Fi công cộng, thử mạng khác.',
        detail: detail,
      );
    }
    if (type == WebResourceErrorType.TOO_MANY_REDIRECTS || type == WebResourceErrorType.REDIRECT_FAILED) {
      return WebLoadError(
        icon: Icons.sync_problem_rounded,
        title: 'Trang chuyển hướng liên tục',
        message: 'Trang đang tự chuyển qua lại không dừng. Thường là lỗi tạm thời của trang, thử lại sau.',
        detail: detail,
      );
    }
    if (type == WebResourceErrorType.UNSAFE_RESOURCE) {
      return WebLoadError(
        icon: Icons.dangerous_outlined,
        title: 'Trang bị cảnh báo nguy hiểm',
        message: 'Google Safe Browsing đánh dấu trang này là lừa đảo hoặc chứa mã độc nên đã chặn.',
        detail: detail,
        canRetry: false,
      );
    }
    if (type == WebResourceErrorType.BAD_URL || type == WebResourceErrorType.UNSUPPORTED_SCHEME) {
      return WebLoadError(
        icon: Icons.link_off_rounded,
        title: 'Địa chỉ không hợp lệ',
        message: 'Đường dẫn này không mở được trong ứng dụng.',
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
        title: 'Không kết nối được tới máy chủ',
        message: 'Máy chủ của trang không phản hồi, có thể đang bảo trì hoặc bị nhà mạng chặn. Thử lại sau ít phút.',
        detail: detail,
        maybeOffline: true,
      );
    }
    return WebLoadError(
      icon: Icons.error_outline_rounded,
      title: 'Không tải được trang',
      message: 'Đã có lỗi khi tải trang. Thử lại; nếu vẫn lỗi, kiểm tra mạng hoặc thử lại sau.',
      detail: detail,
    );
  }

  /// Máy chủ trả về mã lỗi HTTP cho trang chính.
  static WebLoadError http(int code, [String? reason]) {
    final detail = 'HTTP $code${reason == null || reason.isEmpty ? '' : ' $reason'}';
    return switch (code) {
      401 || 403 => WebLoadError(
        icon: Icons.block_rounded,
        title: 'Trang từ chối truy cập ($code)',
        message: 'Có thể cần đăng nhập, cần xác minh trình duyệt, hoặc trang chặn truy cập từ khu vực của bạn.',
        detail: detail,
      ),
      404 || 410 => WebLoadError(
        icon: Icons.search_off_rounded,
        title: 'Không tìm thấy trang ($code)',
        message: 'Trang đã bị xóa hoặc đổi địa chỉ.',
        detail: detail,
      ),
      429 => WebLoadError(
        icon: Icons.speed_rounded,
        title: 'Tải trang quá nhanh (429)',
        message: 'Trang tạm chặn vì nhận quá nhiều yêu cầu trong thời gian ngắn. Đợi một lúc rồi thử lại.',
        detail: detail,
      ),
      >= 500 => WebLoadError(
        icon: Icons.dns_outlined,
        title: 'Máy chủ của trang gặp sự cố ($code)',
        message: 'Lỗi nằm ở phía trang web, không phải do ứng dụng hay mạng của bạn. Thử lại sau ít phút.',
        detail: detail,
      ),
      _ => WebLoadError(
        icon: Icons.error_outline_rounded,
        title: 'Trang trả về lỗi ($code)',
        message: 'Trang không mở được như bình thường. Thử lại sau.',
        detail: detail,
      ),
    };
  }

  /// Tiến trình hiển thị trang bị hệ thống dừng (thiếu bộ nhớ hoặc lỗi).
  static const crashed = WebLoadError(
    icon: Icons.memory_rounded,
    title: 'Trang bị dừng đột ngột',
    message: 'Trang dùng quá nhiều bộ nhớ hoặc gặp lỗi nên hệ thống đã đóng nó. Bấm Thử lại để mở lại.',
  );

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
