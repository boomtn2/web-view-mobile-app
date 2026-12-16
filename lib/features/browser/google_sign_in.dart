/// Google chặn đăng nhập trong WebView ("disallowed_useragent") bằng cách
/// nhận ra user agent của WebView. Trên các trang đăng nhập của Google, trình
/// duyệt trong app tạm dùng user agent giống trình duyệt thật.
///
/// Chỉ đổi trên trang Google: các trang khác giữ user agent mặc định vì cookie
/// Cloudflare gắn với user agent mà WebView ngầm dùng để tải truyện.
abstract final class GoogleSignIn {
  static final _authHost = RegExp(r'^(accounts\.google\.[a-z.]+|accounts\.youtube\.com|([a-z0-9-]+\.)*google\.com)$');

  /// [url] thuộc luồng đăng nhập Google (accounts.google.com, google.com.vn…).
  static bool isAuthPage(Uri url) =>
      (url.isScheme('https') || url.isScheme('http')) && _authHost.hasMatch(url.host.toLowerCase());

  /// User agent trình duyệt tương ứng với user agent mặc định [webView] của máy:
  /// - Android: dạng rút gọn của Chrome (`Linux; Android 10; K`), cùng phiên
  ///   bản Chrome, bỏ dấu hiệu `; wv` và `Version/4.0`.
  /// - iOS: thêm `Version/… Safari/604.1` như Safari.
  static String userAgent(String webView) {
    final chrome = RegExp(r'Chrome/(\d+)').firstMatch(webView)?.group(1);
    if (chrome != null || webView.contains('Android')) {
      final major = chrome ?? '131';
      return 'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) '
          'Chrome/$major.0.0.0 Mobile Safari/537.36';
    }
    if (webView.contains('Safari/')) return webView;
    final ios = RegExp(r'OS (\d+)_(\d+)').firstMatch(webView);
    final version = ios == null ? '17.0' : '${ios.group(1)}.${ios.group(2)}';
    final mobile = RegExp(r' Mobile/\S+').firstMatch(webView)?.group(0) ?? ' Mobile/15E148';
    final base = webView.replaceFirst(RegExp(r' Mobile/\S+'), '');
    return '$base Version/$version$mobile Safari/604.1';
  }
}
