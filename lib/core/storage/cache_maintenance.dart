import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';

import 'app_storage.dart';

/// Chỉ đụng đến WebView khi mở trang web đầu tiên, không xoá cookie.
abstract final class CacheMaintenance {
  static const Duration webViewCacheMaxAge = Duration(days: 1);

  static final Future<void> _ready = _prepare();
  static Future<void> webView() => _ready;

  static Future<void> _prepare() async {
    try {
      await _clearWebViewCacheDaily();
    } catch (e) {
      debugPrint('Dọn cache lỗi: $e');
    }
  }

  static Future<void> _clearWebViewCacheDaily() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS || Platform.isMacOS)) return;
    final stamp = File(AppStorage.join((await getApplicationCacheDirectory()).path, '.webview_cache_cleared'));
    if (await stamp.exists() && DateTime.now().difference(await stamp.lastModified()) < webViewCacheMaxAge) {
      return;
    }
    await InAppWebViewController.clearAllCache(includeDiskFiles: true);
    await stamp.writeAsString(DateTime.now().toIso8601String());
  }
}
