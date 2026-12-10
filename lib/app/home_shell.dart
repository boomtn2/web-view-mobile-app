import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/widgets/paper/paper.dart';
import '../features/library/presentation/download_cubit.dart';
import '../features/tts/presentation/tts_player.dart';
import '../features/tts/presentation/tts_widgets.dart';
import 'routes.dart';

/// Khung chính với thanh điều hướng giấy: Tủ sách · Lịch sử · Tải về · Khám phá.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final downloading = context.select((DownloadCubit c) => c.state.hasActive);
    return Scaffold(
      body: shell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Đang nghe truyện: trình phát thu nhỏ, chạm để mở chương đang nghe.
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
            child: TtsPlayerBar(compact: true, onOpen: () => _openListening(context)),
          ),
          PaperNavBar(
            selectedIndex: shell.currentIndex,
            // Bấm lại tab đang mở thì về màn hình đầu của tab.
            onSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
            items: [
              const PaperNavItem(
                icon: Icons.collections_bookmark_outlined,
                selectedIcon: Icons.collections_bookmark,
                label: 'Tủ sách',
              ),
              const PaperNavItem(icon: Icons.history, label: 'Lịch sử'),
              PaperNavItem(
                icon: Icons.download_outlined,
                selectedIcon: Icons.download,
                label: 'Tải về',
                badge: downloading,
              ),
              const PaperNavItem(icon: Icons.explore_outlined, selectedIcon: Icons.explore, label: 'Khám phá'),
            ],
          ),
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
