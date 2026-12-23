import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import 'ad_config.dart';

/// Banner AdMob dùng chung cho các màn hình của app.
///
/// Widget tự giải phóng [BannerAd] khi rời màn hình và không dựng gì trên
/// desktop / test runner, nơi Google Mobile Ads không được hỗ trợ.
class AdBanner extends StatelessWidget {
  const AdBanner({super.key, this.padding = EdgeInsets.zero, this.collapsible = false});

  final EdgeInsetsGeometry padding;
  final bool collapsible;

  @override
  Widget build(BuildContext context) {
    if (!AdConfig.supported) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.hasBoundedWidth ? constraints.maxWidth : MediaQuery.sizeOf(context).width;
        final width = (available - MediaQuery.paddingOf(context).horizontal - padding.horizontal).floor();
        if (width < 320) return const SizedBox.shrink();
        final adaptiveWidth = collapsible ? width : null;
        return _BannerSlot(
          key: ValueKey((adaptiveWidth, MediaQuery.orientationOf(context))),
          width: adaptiveWidth,
          padding: padding,
        );
      },
    );
  }
}

class _BannerSlot extends StatefulWidget {
  const _BannerSlot({required super.key, required this.width, required this.padding});
  final EdgeInsetsGeometry padding;
  final int? width;

  @override
  State<_BannerSlot> createState() => _AdBannerState();
}

class _AdBannerState extends State<_BannerSlot> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final width = widget.width;
    AdSize? adaptive;
    try {
      await AdConfig.initialize();
      if (mounted && width != null) adaptive = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    } catch (error) {
      debugPrint('Không khởi tạo được AdMob: $error');
      return;
    }
    if (!mounted) return;
    final ad = BannerAd(
      adUnitId: adaptive == null ? AdConfig.adUnitIdBanner : AdConfig.adUnitIdCollapsible,
      request: adaptive == null ? const AdRequest() : const AdRequest(extras: {'collapsible': 'bottom'}),
      size: adaptive ?? AdSize.banner,
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted || !identical(_ad, ad)) return;
          setState(() {
            _ad = ad as BannerAd;
            _loaded = true;
          });
        },
        onAdFailedToLoad: (ad, error) {
          if (!mounted || !identical(_ad, ad)) return;
          ad.dispose();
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
        child: Center(
          heightFactor: 1,
          child: SizedBox(
            width: ad.size.width.toDouble(),
            height: ad.size.height.toDouble(),
            child: AdWidget(ad: ad),
          ),
        ),
      ),
    );
  }
}
