import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'app_storage.dart';
import 'disk_cache.dart';

/// Dọn bộ nhớ đệm lúc khởi động (chạy nền, không chặn giao diện):
/// * xoá mục quá hạn của [DiskCache.data] (1 ngày) và [DiskCache.images];
/// * xoá cache HTTP của WebView mỗi ngày một lần, để WebView không dùng dữ
///   liệu cũ quá 1 ngày (cookie/đăng nhập không bị ảnh hưởng).
abstract final class CacheMaintenance {
  static const Duration webViewCacheMaxAge = Duration(days: 1);

  static Future<void> run() async {
    try {
      await Future.wait([DiskCache.data.prune(), DiskCache.images.prune(), DiskCache.comic.prune(), _clearWebViewCacheDaily()]);
    } catch (e) {
      debugPrint('Dọn cache lỗi: $e');
    }
  }

  static Future<void> _clearWebViewCacheDaily() async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS || Platform.isMacOS)) return;
    final stamp = File(AppStorage.join((await DiskCache.data.dir()).parent.path, '.webview_cache_cleared'));
    if (await stamp.exists() && DateTime.now().difference(await stamp.lastModified()) < webViewCacheMaxAge) {
      return;
    }
    await InAppWebViewController.clearAllCache(includeDiskFiles: true);
    await stamp.writeAsString(DateTime.now().toIso8601String());
  }
}
