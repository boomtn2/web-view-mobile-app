import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview/features/reader/domain/reader_settings.dart';
import 'package:webview/features/reader/presentation/widgets/pages/scroll_reader_view.dart';
import 'package:webview/l10n/l10n.dart';

void main() {
  testWidgets('Long chapter builds a window, follows distant speech and reaches the footer', (tester) async {
    final key = GlobalKey<ScrollReaderViewState>();
    final paragraphs = List.generate(1000, (i) => i % 7 == 0 && i > 0 ? 'Long paragraph $i ' * 18 : 'Paragraph $i');
    Widget reader(int? highlight) => MaterialApp(
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: ScrollReaderView(
          key: key,
          title: 'Chapter',
          paragraphs: paragraphs,
          settings: const ReaderSettings(indent: false),
          initialFraction: 0,
          padding: EdgeInsets.zero,
          highlightParagraph: highlight,
          onProgress: (_) {},
          onTap: (_) {},
        ),
      ),
    );
    await tester.pumpWidget(reader(null));
    await tester.pumpAndSettle();
    expect(find.text('Paragraph 0'), findsOneWidget);
    expect(find.text('Paragraph 800', skipOffstage: false), findsNothing);
    await tester.pumpWidget(reader(800));
    await tester.pumpAndSettle();
    expect(find.text('Paragraph 800').hitTestable(), findsOneWidget);
    expect(find.text('Paragraph 0', skipOffstage: false), findsNothing);
    key.currentState!.jumpToFraction(1);
    await tester.pumpAndSettle();
    expect(find.text('Paragraph 999').hitTestable(), findsOneWidget);
    key.currentState!.jumpToFraction(0);
    await tester.pumpAndSettle();
    expect(find.text('Chapter').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
