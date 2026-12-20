import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview/core/widgets/dialogs.dart';
import 'package:webview/l10n/l10n.dart';

void main() {
  testWidgets('askText keeps the field alive during the exit animation', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Text('Home')),
      ),
    );
    final context = tester.element(find.text('Home'));
    final result = askText(context, title: 'Title', initial: 'Original');
    await tester.pumpAndSettle();
    expect(find.text('Original'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  Updated  ');
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    expect(await result, 'Updated');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(EditableText, skipOffstage: false), findsNothing);
  });
}
