import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/widgets/paper/paper.dart';
import '../features/audiobook/presentation/audio_book_widgets.dart';
import '../features/library/presentation/download_cubit.dart';
import '../features/tts/presentation/tts_player.dart';
import '../features/tts/presentation/tts_widgets.dart';
import '../l10n/l10n.dart';
import 'routes.dart';

/// Khung chính với thanh điều hướng giấy: Tủ sách · Lịch sử · Khám phá · Cài đặt.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  bool? _dark;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dark = context.paper.isDark;
    if (_dark == dark) return;
    _dark = dark;
    unawaited(_warmAssets(dark));
  }

  Future<void> _warmAssets(bool dark) async {
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    if (!mounted || _dark != dark) return;
    // Chỉ nạp bộ đang dùng. Các tab chia sẻ cùng ảnh trong ImageCache.
    for (final name in const ['page', 'card_0', 'card_1', 'nav', 'fret', 'seal', 'frame_0', 'frame_1', 'cinnabar_1']) {
      final scale = switch (name) {
        'page' => 1.0,
        'seal' => 3.0,
        _ => 2.0,
      };
      unawaited(precacheImage(paperAsset(context, name, scale: scale), context));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RepaintBoundary(child: widget.shell),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Đang nghe truyện: trình phát thu nhỏ, chạm để mở chương đang nghe.
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
            child: TtsPlayerBar(compact: true, onOpen: () => _openListening(context)),
          ),
          // Đang nghe truyện audio: chạm để mở trình phát.
          const Padding(padding: EdgeInsets.fromLTRB(8, 0, 8, 4), child: AudioBookBar()),
          RepaintBoundary(child: _NavBar(shell: widget.shell)),
        ],
      ),
    );
  }

  void _openListening(BuildContext context) {
    final s = context.read<TtsPlayer>().state;
    final url = s.chapterUrl;
    if (url == null) return;
    context.push(Routes.read(url, bookUrl: s.bookUrl, bookTitle: s.bookTitle, progress: s.fraction));
  }
}

/// Thanh điều hướng; chỉ nó dựng lại khi dấu "đang tải" bật/tắt.
class _NavBar extends StatelessWidget {
  const _NavBar({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final downloading = context.select((DownloadCubit c) => c.state.hasActive);
    return PaperNavBar(
      selectedIndex: shell.currentIndex,
      // Bấm lại tab đang mở thì về màn hình đầu của tab.
      onSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
      items: [
        PaperNavItem(
          icon: Icons.collections_bookmark_outlined,
          selectedIcon: Icons.collections_bookmark,
          label: context.l10n.navShelf,
          badge: downloading,
        ),
        PaperNavItem(icon: Icons.history, label: context.l10n.navHistory),
        PaperNavItem(icon: Icons.explore_outlined, selectedIcon: Icons.explore, label: context.l10n.navExplore),
        PaperNavItem(icon: Icons.settings_outlined, selectedIcon: Icons.settings, label: context.l10n.settings),
      ],
    );
  }
}
