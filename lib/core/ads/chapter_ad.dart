import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_config.dart';

enum ChapterAdAction { skip, preload, show }

class ChapterAdPolicy {
  int _count = 0;
  Duration? _lastShown;

  ChapterAdAction next(Duration now, {required bool ready}) {
    final last = _lastShown;
    if (last != null && now - last < AdConfig.interstitialInterval) return ChapterAdAction.skip;
    _count++;
    if (_count >= AdConfig.chaptersPerAd && ready) {
      _count = 0;
      _lastShown = now;
      return ChapterAdAction.show;
    }
    return _count >= AdConfig.chaptersPerAd - 1 && !ready ? ChapterAdAction.preload : ChapterAdAction.skip;
  }
}

class ChapterAd {
  static final _policy = ChapterAdPolicy();
  static final _clock = Stopwatch()..start();
  InterstitialAd? _ad;
  Duration? _loadedAt;
  bool _loading = false;
  bool _disposed = false;

  Future<void> _preload() async {
    if (_loading || _disposed) return;
    _loading = true;
    try {
      await AdConfig.initialize();
      if (_disposed) return;
      await InterstitialAd.load(
        adUnitId: AdConfig.adUnitIdInterstitial,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _loading = false;
            if (_disposed) {
              ad.dispose();
              return;
            }
            _loadedAt = _clock.elapsed;
            _ad = ad;
          },
          onAdFailedToLoad: (error) {
            _loading = false;
            debugPrint('Không tải được quảng cáo xen kẽ: $error');
          },
        ),
      );
    } catch (error) {
      _loading = false;
      debugPrint('Lỗi tải quảng cáo xen kẽ: $error');
    }
  }

  // Trả về null để chuyển chương ngay nếu chưa có quảng cáo sẵn.
  Future<void>? onNext() {
    if (!AdConfig.supported || _disposed || WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return null;
    }
    final now = _clock.elapsed;
    if (_ad != null && now - _loadedAt! >= const Duration(minutes: 55)) {
      unawaited(_ad?.dispose());
      _ad = null;
    }
    switch (_policy.next(now, ready: _ad != null)) {
      case ChapterAdAction.skip:
        return null;
      case ChapterAdAction.preload:
        unawaited(_preload());
        return null;
      case ChapterAdAction.show:
        final ad = _ad!;
        _ad = null;
        return _show(ad);
    }
  }

  Future<void> _show(InterstitialAd ad) async {
    final done = Completer<void>();
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, error) {
        debugPrint('Không hiển thị được quảng cáo xen kẽ: $error');
        finish();
      },
    );
    try {
      await ad.show();
      await done.future;
    } catch (error) {
      debugPrint('Lỗi mở quảng cáo xen kẽ: $error');
    } finally {
      unawaited(ad.dispose());
    }
  }

  void dispose() {
    _disposed = true;
    unawaited(_ad?.dispose());
    _ad = null;
  }
}
