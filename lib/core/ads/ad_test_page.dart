import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import 'ad_banner.dart';
import 'ad_config.dart';
import 'feed_ad.dart';

enum _Full {
  interstitial('Interstitial'),
  rewarded('Rewarded'),
  rewardedInterstitial('Rewarded Interstitial'),
  open('App Open');

  const _Full(this.label);
  final String label;
}

/// Full-screen samples are only armed by the user on this route.
class AdTestPage extends StatefulWidget {
  const AdTestPage({super.key});
  @override
  State<AdTestPage> createState() => _AdTestPageState();
}

class _AdTestPageState extends State<AdTestPage> with WidgetsBindingObserver {
  _Full? _selected;
  AdWithoutView? _ready;
  AdWithoutView? _showing;
  Timer? _expiry;
  bool _paused = false;
  int _request = 0;
  int _points = 0;
  String? _message;
  int _sample = 0;
  int _revision = 0;

  String tr(String vi, String en) => Localizations.localeOf(context).languageCode == 'vi' ? vi : en;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _expiry?.cancel();
    _ready?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_ready is! AppOpenAd) return;
    if (state == AppLifecycleState.paused) _paused = true;
    if (state == AppLifecycleState.resumed && _paused && ModalRoute.of(context)?.isCurrent == true) {
      _paused = false;
      unawaited(_show());
    }
  }

  void _reset([String? message]) {
    _request++;
    _expiry?.cancel();
    _ready?.dispose();
    _ready = null;
    _paused = false;
    if (mounted) {
      setState(() {
        _selected = null;
        _message = message;
      });
    }
  }

  Future<void> _load(_Full kind) async {
    if (_selected != null) return;
    final id = ++_request;
    setState(() {
      _selected = kind;
      _message = null;
    });
    void fail(Object error) {
      if (mounted && id == _request) _reset(error.toString());
    }

    void loaded(AdWithoutView ad) {
      if (!mounted || id != _request) {
        ad.dispose();
        return;
      }
      _expiry?.cancel();
      setState(() => _ready = ad);
      _expiry = Timer(
        const Duration(minutes: 10),
        () => _reset(tr('Đã hết hạn, hãy tải lại.', 'Expired. Load again.')),
      );
    }

    _expiry = Timer(const Duration(seconds: 45), () => fail(tr('Hết thời gian tải.', 'Load timed out.')));
    try {
      await AdConfig.initialize();
      if (!mounted || id != _request) return;
      const request = AdRequest();
      await switch (kind) {
        _Full.open => AppOpenAd.load(
          adUnitId: AdConfig.adUnitIdAppOpen,
          request: request,
          adLoadCallback: AppOpenAdLoadCallback(onAdLoaded: loaded, onAdFailedToLoad: fail),
        ),
        _Full.interstitial => InterstitialAd.load(
          adUnitId: AdConfig.adUnitIdInterstitial,
          request: request,
          adLoadCallback: InterstitialAdLoadCallback(onAdLoaded: loaded, onAdFailedToLoad: fail),
        ),
        _Full.rewarded => RewardedAd.load(
          adUnitId: AdConfig.adUnitIdRewarded,
          request: request,
          rewardedAdLoadCallback: RewardedAdLoadCallback(onAdLoaded: loaded, onAdFailedToLoad: fail),
        ),
        _Full.rewardedInterstitial => RewardedInterstitialAd.load(
          adUnitId: AdConfig.adUnitIdRewardedInterstitial,
          request: request,
          rewardedInterstitialAdLoadCallback: RewardedInterstitialAdLoadCallback(
            onAdLoaded: loaded,
            onAdFailedToLoad: fail,
          ),
        ),
      };
    } catch (e) {
      fail(e);
    }
  }

  void _finish(Ad ad, [Object? error]) {
    if (!identical(_showing, ad)) return;
    _showing = null;
    ad.dispose();
    if (mounted) _reset(error?.toString() ?? tr('Đã đóng quảng cáo.', 'Ad dismissed.'));
  }

  FullScreenContentCallback<T> _callbacks<T extends Ad>() =>
      FullScreenContentCallback<T>(onAdDismissedFullScreenContent: _finish, onAdFailedToShowFullScreenContent: _finish);

  Future<void> _show() async {
    final ad = _ready;
    if (ad == null || _showing != null) return;
    _expiry?.cancel();
    setState(() {
      _ready = null;
      _showing = ad;
    });
    var earned = false;
    void reward(AdWithoutView _, RewardItem item) {
      if (mounted && !earned) {
        earned = true;
        setState(() => _points++);
      }
    }

    try {
      switch (ad) {
        case AppOpenAd():
          ad.fullScreenContentCallback = _callbacks<AppOpenAd>();
          await ad.show();
        case InterstitialAd():
          ad.fullScreenContentCallback = _callbacks<InterstitialAd>();
          await ad.show();
        case RewardedAd():
          ad.fullScreenContentCallback = _callbacks<RewardedAd>();
          await ad.show(onUserEarnedReward: reward);
        case RewardedInterstitialAd():
          ad.fullScreenContentCallback = _callbacks<RewardedInterstitialAd>();
          await ad.show(onUserEarnedReward: reward);
      }
    } catch (e) {
      _finish(ad, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _selected;
    final reward = active == _Full.rewarded || active == _Full.rewardedInterstitial;
    const samples = ['Native Small', 'Native Medium', 'Inline Adaptive', 'Banner', 'Collapsible'];
    return Scaffold(
      appBar: AppBar(title: Text(tr('Thử quảng cáo', 'Test ads'))),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: 3,
          itemBuilder: (context, i) => switch (i) {
            0 => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Điểm thử trong màn hình này · $_points', 'Test points on this screen · $_points'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                if (active == null)
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final kind in _Full.values)
                        OutlinedButton(onPressed: () => _load(kind), child: Text(kind.label)),
                    ],
                  )
                else ...[
                  Text(active.label),
                  if (_ready == null)
                    const LinearProgressIndicator()
                  else if (active == _Full.open)
                    Text(
                      tr(
                        'Đã sẵn sàng. Về màn hình chính rồi mở lại ứng dụng để thử một lần.',
                        'Ready. Go home and return to this app to test once.',
                      ),
                    )
                  else ...[
                    if (reward)
                      Text(
                        tr(
                          'Xem hết quảng cáo để nhận 1 điểm thử. Điểm sẽ mất khi rời màn hình này.',
                          'Watch to earn one test point. Points reset when leaving this screen.',
                        ),
                      ),
                    FilledButton(onPressed: _show, child: Text(tr('Hiển thị', 'Show'))),
                  ],
                  if (_showing == null) TextButton(onPressed: _reset, child: Text(tr('Bỏ qua', 'Skip'))),
                ],
                if (_message != null) Text(_message!, maxLines: 5, overflow: TextOverflow.ellipsis),
                const Divider(height: 32),
              ],
            ),
            1 => Wrap(
              spacing: 8,
              children: [
                for (final (n, label) in samples.indexed)
                  ChoiceChip(
                    label: Text(label),
                    selected: n == _sample,
                    onSelected: (_) => setState(() {
                      _sample = n;
                      _revision++;
                    }),
                  ),
                IconButton(onPressed: () => setState(() => _revision++), icon: const Icon(Icons.refresh)),
              ],
            ),
            _ =>
              _sample < 3
                  ? FeedAd(key: ValueKey(_revision), format: FeedFormat.values[_sample], preview: true)
                  : const SizedBox.shrink(),
          },
        ),
      ),
      bottomNavigationBar: _sample >= 3 ? AdBanner(key: ValueKey(_revision), collapsible: _sample == 4) : null,
    );
  }
}
