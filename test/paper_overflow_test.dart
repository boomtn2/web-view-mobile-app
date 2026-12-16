import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview/core/widgets/paper/paper_bars.dart';
import 'package:webview/core/widgets/paper/paper_button.dart';

/// Các khung kích thước cố định không được tràn khi chữ hệ thống phóng to (Android cho tới 2.0).
void main() {
  Widget scaled(Widget child) => MaterialApp(
    home: MediaQuery(
      data: const MediaQueryData(size: Size(360, 780), textScaler: TextScaler.linear(2)),
      child: Scaffold(body: child),
    ),
  );

  testWidgets('thanh điều hướng giấy không tràn ở cỡ chữ 2.0', (tester) async {
    await tester.pumpWidget(
      scaled(
        Align(
          alignment: Alignment.bottomCenter,
          child: PaperNavBar(
            items: const [
              PaperNavItem(icon: Icons.book, label: 'Shelf'),
              PaperNavItem(icon: Icons.history, label: 'History'),
              PaperNavItem(icon: Icons.download, label: 'Downloads'),
              PaperNavItem(icon: Icons.explore, label: 'Explore'),
            ],
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('ô menu giấy không tràn ở cỡ chữ 2.0', (tester) async {
    await tester.pumpWidget(
      scaled(
        Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              PaperTile(icon: Icons.list, label: 'Table of contents', onPressed: () {}),
              PaperTile(icon: Icons.text_fields, label: 'Appearance', onPressed: () {}),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
