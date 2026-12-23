import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import 'ad_config.dart';

enum FeedFormat { small, medium, inline }

/// Keep the source indices unchanged for pagination and swipe-to-delete.
class FeedRows {
  const FeedRows(this.count, this.interval) : assert(interval > 0);
  final int count;
  final int interval;
  int get length => count + count ~/ interval;
  int? sourceIndex(int row) => row % (interval + 1) == interval ? null : row - row ~/ (interval + 1);
}

class FeedAd extends StatelessWidget {
  const FeedAd({super.key, this.format = FeedFormat.small, this.preview = false});
  final FeedFormat format;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    if (!AdConfig.testPlacements || !AdConfig.supported || !TickerMode.valuesOf(context).enabled) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth.clamp(0, 600).floor();
        if (width < 280) return const SizedBox.shrink();
        return _Slot(key: ValueKey((width, format)), width: width, format: format, preview: preview);
      },
    );
  }
}

class _Slot extends StatefulWidget {
  const _Slot({required super.key, required this.width, required this.format, required this.preview});
  final int width;
  final FeedFormat format;
  final bool preview;
  @override
  State<_Slot> createState() => _SlotState();
}

class _SlotState extends State<_Slot> {
  static final _inlineSupported = _checkInline();
  static Future<bool> _checkInline() async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      return await const MethodChannel('webview/ad_capabilities').invokeMethod<bool>('inline') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  AdWithView? _ad;
  AdSize? _size;
  String? _error;
  bool _fallback = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  void _failed(Object error) {
    if (!mounted) return;
    _ad?.dispose();
    _ad = null;
    debugPrint('AdMob ${widget.format.name}: $error');
    setState(() {
      _error = error.toString();
      _size = null;
    });
  }

  Future<void> _load() async {
    final width = widget.width;
    final medium = widget.format == FeedFormat.medium;
    try {
      await AdConfig.initialize();
      if (!mounted) return;
      final inline = widget.format == FeedFormat.inline && await _inlineSupported;
      if (!mounted) return;
      _fallback = widget.format == FeedFormat.inline && !inline;
      if (inline) {
        _ad = BannerAd(
          adUnitId: AdConfig.adUnitIdInline,
          request: const AdRequest(),
          size: AdSize.getInlineAdaptiveBannerAdSize(width, 180),
          listener: BannerAdListener(
            onAdLoaded: (ad) async {
              try {
                final size = await (ad as BannerAd).getPlatformAdSize();
                if (!mounted || !identical(ad, _ad)) return;
                if (size == null || size.height <= 0) {
                  _failed('Kích thước banner không hợp lệ');
                  return;
                }
                setState(() => _size = size);
              } catch (e) {
                _failed(e);
              }
            },
            onAdFailedToLoad: (_, error) => _failed(error),
          ),
        );
      } else {
        _ad = NativeAd(
          adUnitId: AdConfig.adUnitIdNative,
          request: const AdRequest(),
          nativeTemplateStyle: NativeTemplateStyle(templateType: medium ? TemplateType.medium : TemplateType.small),
          listener: NativeAdListener(
            onAdLoaded: (ad) {
              if (mounted && identical(ad, _ad)) {
                setState(() => _size = AdSize(width: width, height: medium ? 360 : 110));
              }
            },
            onAdFailedToLoad: (_, error) => _failed(error),
          ),
        );
      }
      await _ad!.load();
    } catch (e) {
      _failed(e);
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
    final size = _size;
    final ad = _ad;
    if (size == null || ad == null) {
      if (!widget.preview) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(_error ?? 'Đang tải quảng cáo…', maxLines: 5, overflow: TextOverflow.ellipsis),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          if (_fallback && widget.preview) const Text('Thiết bị này dùng Native Small thay Inline.'),
          SizedBox(
            width: size.width.toDouble(),
            height: size.height.toDouble(),
            child: AdWidget(ad: ad),
          ),
        ],
      ),
    );
  }
}
