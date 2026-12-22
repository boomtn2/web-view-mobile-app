import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ads/ad_banner.dart';
import '../core/widgets/paper/paper.dart';
import '../features/audiobook/presentation/audio_book_widgets.dart';
import '../features/library/presentation/download_cubit.dart';
import '../features/tts/data/listen_store.dart';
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
  @override
  Widget build(BuildContext context) {
    final listen = context.read<ListenStore?>();
    return Scaffold(
      body: RepaintBoundary(child: widget.shell),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AdBanner(),
          if (listen != null)
            ValueListenableBuilder<bool>(
              valueListenable: listen.ready,
              builder: (_, ready, _) => ready
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                          child: TtsPlayerBar(compact: true, onOpen: () => _openListening(context)),
                        ),
                        const Padding(padding: EdgeInsets.fromLTRB(8, 0, 8, 4), child: AudioBookBar()),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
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
