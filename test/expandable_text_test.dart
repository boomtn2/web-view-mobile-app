import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview/core/widgets/expandable_text.dart';
import 'package:webview/l10n/app_localizations.dart';

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('vi'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: SingleChildScrollView(child: SizedBox(width: 200, child: child)),
  ),
);

void main() {
  testWidgets('chữ ngắn: hiện bình thường, không có "Xem thêm"', (tester) async {
    await tester.pumpWidget(_app(const ExpandableText('Tác giả: Ngắn', maxLines: 2)));
    expect(find.text('Xem thêm'), findsNothing);
    expect(tester.widget<Text>(find.text('Tác giả: Ngắn')).maxLines, 2);
  });

  testWidgets('chữ dài: thu gọn kèm "Xem thêm", chạm thì hiện đủ, chạm lại thì thu gọn', (tester) async {
    final long = List.filled(40, 'Giới thiệu rất dài').join(' ');
    await tester.pumpWidget(_app(ExpandableText(long, maxLines: 3)));
    Text text() => tester.widget<Text>(find.text(long));
    expect(text().maxLines, 3);
    expect(text().overflow, TextOverflow.ellipsis);
    final collapsed = tester.getSize(find.text(long)).height;

    await tester.tap(find.text('Xem thêm'));
    await tester.pump();
    expect(text().maxLines, isNull);
    expect(tester.getSize(find.text(long)).height, greaterThan(collapsed));
    expect(find.text('Thu gọn'), findsOneWidget);

    await tester.ensureVisible(find.text('Thu gọn'));
    await tester.tap(find.text('Thu gọn'));
    await tester.pump();
    expect(text().maxLines, 3);
  });
}
