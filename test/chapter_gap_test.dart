import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/source/data/plugin_source.dart';

class _Clock extends Fake implements Stopwatch {
  @override
  Duration elapsed = Duration.zero;
  @override
  void reset() => elapsed = Duration.zero;
  @override
  void start() {}
}

void main() {
  test('Chapter pacing is per source and counts elapsed saving time', () {
    final clock = _Clock();
    final gap = ChapterGap(random: Random(42), clock: clock);
    expect(gap.remaining, Duration.zero);
    final intervals = <Duration>{};
    for (var i = 0; i < 100; i++) {
      gap.restart();
      final full = gap.remaining;
      intervals.add(full);
      expect(full.inMilliseconds, inInclusiveRange(1000, 2000));
      clock.elapsed = const Duration(milliseconds: 600);
      expect(gap.remaining, full - clock.elapsed);
      clock.elapsed = const Duration(seconds: 3);
      expect(gap.remaining, Duration.zero);
    }
    expect(intervals.length, greaterThan(1));
    gap.restart();
    expect(ChapterGap().remaining, Duration.zero);
  });
}
