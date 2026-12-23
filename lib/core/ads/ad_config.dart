import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Cấu hình AdMob dùng trong giai đoạn phát triển.
///
/// Các ID ở đây là ID quảng cáo mẫu của Google, không phải ID sản phẩm thật.
/// Đổi sang ID của ứng dụng trước khi phát hành.
abstract final class AdConfig {
  static Future<InitializationStatus>? _initialization;

  static Future<void> initialize() async {
    try {
      await (_initialization ??= MobileAds.instance.initialize());
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  static const chaptersPerAd = 3;
  static const testPlacements = bool.fromEnvironment('TEST_ADS', defaultValue: true);

  static String get adUnitIdInline =>
      _forPlatform(android: 'ca-app-pub-3940256099942544/9214589741', ios: 'ca-app-pub-3940256099942544/2435281174');

  static String get adUnitIdAppOpen =>
      _forPlatform(android: 'ca-app-pub-3940256099942544/9257395921', ios: 'ca-app-pub-3940256099942544/5575463023');
  static const interstitialInterval = Duration(minutes: 5);

  static String get adUnitIdCollapsible =>
      _forPlatform(android: 'ca-app-pub-3940256099942544/2014213617', ios: 'ca-app-pub-3940256099942544/8388050270');

  static bool get supported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
  }

  static String _forPlatform({required String android, required String ios}) => switch (defaultTargetPlatform) {
    TargetPlatform.android => android,
    TargetPlatform.iOS => ios,
    _ => throw UnsupportedError('AdMob chỉ được bật trên Android và iOS'),
  };

  static String get adUnitIdBanner =>
      _forPlatform(android: 'ca-app-pub-3940256099942544/6300978111', ios: 'ca-app-pub-3940256099942544/2934735716');

  static String get adUnitIdInterstitial =>
      _forPlatform(android: 'ca-app-pub-3940256099942544/1033173712', ios: 'ca-app-pub-3940256099942544/4411468910');

  static String get adUnitIdRewarded =>
      _forPlatform(android: 'ca-app-pub-3940256099942544/5224354917', ios: 'ca-app-pub-3940256099942544/1712485313');

  static String get adUnitIdRewardedInterstitial =>
      _forPlatform(android: 'ca-app-pub-3940256099942544/5354046379', ios: 'ca-app-pub-3940256099942544/6978759866');

  static String get adUnitIdNative =>
      _forPlatform(android: 'ca-app-pub-3940256099942544/2247696110', ios: 'ca-app-pub-3940256099942544/3986624511');

  // Google dùng chung native test ID cho các vị trí native trong app.
  static String get adUnitIdNativeDetail => adUnitIdNative;
  static String get adUnitIdNativeItem1 => adUnitIdNative;
  static String get adUnitIdNativeItem2 => adUnitIdNative;
  static String get adUnitIdNativeItem3 => adUnitIdNative;
  static String get adUnitIdNativeItem4 => adUnitIdNative;

  /// Tên cũ, giữ lại để các widget banner hiện có không bị breaking change.
  static String get bannerAdUnitId => adUnitIdBanner;
}
