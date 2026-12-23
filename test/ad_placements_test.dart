import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview/core/ads/ad_banner.dart';
import 'package:webview/core/ads/ad_test_page.dart';
import 'package:webview/core/ads/feed_ad.dart';

void main() {
  test('Ad slots preserve order and never skip the final book', () {
    for (final interval in [8, 12]) {
      for (final count in [0, 1, 7, 8, 9, 12, 16, 24, 101]) {
        final rows = FeedRows(count, interval);
        final indices = List.generate(rows.length, rows.sourceIndex);
        expect(indices.whereType<int>(), List.generate(count, (i) => i));
        expect(indices.where((i) => i == null).length, count ~/ interval);
        if (count >= interval) expect(indices[interval], isNull);
      }
    }
  });

  testWidgets('Test page switches between samples and never auto-opens a fullscreen ad', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AdTestPage()));
    await tester.pump();
    expect(tester.widget<FeedAd>(find.byType(FeedAd)).format, FeedFormat.small);
    for (final label in ['App Open', 'Rewarded', 'Rewarded Interstitial', 'Interstitial']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('Native Medium'));
    await tester.pump();
    expect(tester.widget<FeedAd>(find.byType(FeedAd)).format, FeedFormat.medium);
    await tester.tap(find.text('Collapsible'));
    await tester.pump();
    expect(find.byType(FeedAd), findsNothing);
    expect(tester.widget<AdBanner>(find.byType(AdBanner)).collapsible, isTrue);
    expect(tester.takeException(), isNull);
  });
}
