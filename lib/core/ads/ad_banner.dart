import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import 'ad_config.dart';

/// Banner AdMob dùng chung cho các màn hình của app.
///
/// Widget tự giải phóng [BannerAd] khi rời màn hình và không dựng gì trên
/// desktop / test runner, nơi Google Mobile Ads không được hỗ trợ.
class AdBanner extends StatefulWidget {
  const AdBanner({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsetsGeometry padding;

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  static Future<InitializationStatus>? _initialization;
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    if (AdConfig.supported) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
  }

  Future<void> _load() async {
    try {
      await (_initialization ??= MobileAds.instance.initialize());
    } catch (error) {
      _initialization = null;
      debugPrint('Không khởi tạo được AdMob: $error');
      return;
    }
    if (!mounted) return;
    final ad = BannerAd(
      adUnitId: AdConfig.adUnitIdBanner,
      request: const AdRequest(),
      size: AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() {
            _ad = ad as BannerAd;
            _loaded = true;
          });
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          if (!mounted) return;
          setState(() {
            if (identical(_ad, ad)) _ad = null;
            _loaded = false;
          });
          debugPrint('Không tải được banner quảng cáo: $error');
        },
      ),
    );
    _ad = ad;
    try {
      await ad.load();
    } catch (error) {
      if (identical(_ad, ad)) {
        _ad = null;
        await ad.dispose();
      }
      debugPrint('Không gửi được yêu cầu banner: $error');
    }
  }

  @override
  void dispose() {
    _ad?.dispose();
    _ad = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: Padding(
        padding: widget.padding,
        child: SizedBox(
          width: ad.size.width.toDouble(),
          height: ad.size.height.toDouble(),
          child: AdWidget(ad: ad),
        ),
      ),
    );
  }
}
