import 'package:flutter_test/flutter_test.dart';
import 'package:webview/core/ads/chapter_ad.dart';

void main() {
  test('Preload on second transition, show on third and respect cooldown', () {
    final policy = ChapterAdPolicy();
    ChapterAdAction next(int minutes, bool ready) => policy.next(Duration(minutes: minutes), ready: ready);
    expect(next(0, false), ChapterAdAction.skip);
    expect(next(0, false), ChapterAdAction.preload);
    expect(next(1, true), ChapterAdAction.show);
    expect(next(2, false), ChapterAdAction.skip);
    expect(next(5, false), ChapterAdAction.skip);
    expect(next(6, false), ChapterAdAction.skip);
    expect(next(6, false), ChapterAdAction.preload);
    expect(next(6, false), ChapterAdAction.preload);
    expect(next(7, true), ChapterAdAction.show);
  });
}
