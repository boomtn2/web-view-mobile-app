import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:webview/l10n/app_localizations.dart';

void main() {
  test('Comic history labels and page counts follow the selected language', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final vi = lookupAppLocalizations(const Locale('vi'));
    expect(en.tabComics, 'Comics');
    expect(vi.tabComics, 'Dịch tranh');
    expect(en.comicPageCount(1), '1 page');
    expect(en.comicPageCount(12), '12 pages');
    expect(vi.comicPageCount(12), '12 trang');
    expect(en.comicDeleteTitle, 'Delete translation?');
    expect(vi.comicDeleteTitle, 'Xoá bản dịch?');
    for (final l in [en, vi]) {
      expect(l.comicDeleteMessage('Chương 1'), contains('Chương 1'));
    }
  });
}
