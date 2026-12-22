import 'package:flutter/foundation.dart';

/// Cấu hình AdMob dùng trong giai đoạn phát triển.
///
/// Các ID ở đây là ID quảng cáo mẫu của Google, không phải ID sản phẩm thật.
/// Đổi sang ID của ứng dụng trước khi phát hành.
abstract final class AdConfig {
  static bool get supported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
  }

  static String get bannerAdUnitId => switch (defaultTargetPlatform) {
    TargetPlatform.android => 'ca-app-pub-3940256099942544/6300978111',
    TargetPlatform.iOS => 'ca-app-pub-3940256099942544/2934735716',
    _ => throw UnsupportedError('AdMob chỉ được bật trên Android và iOS'),
  };
}
