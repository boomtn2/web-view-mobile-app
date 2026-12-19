import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';
import '../../reader/presentation/reader_settings_cubit.dart';
import '../domain/comic_image_mode.dart';

/// Mở bảng điều chỉnh kích thước ảnh truyện tranh.
Future<void> showComicImageSettingsSheet(BuildContext context) {
  final cubit = context.read<ReaderSettingsCubit>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => BlocProvider.value(value: cubit, child: const _ComicImageSettingsSheet()),
  );
}

class _ComicImageSettingsSheet extends StatelessWidget {
  const _ComicImageSettingsSheet();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<ReaderSettingsCubit>().state;
    final update = context.read<ReaderSettingsCubit>().update;
    final l = context.l10n;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ComicLabel(l.comicImageMode),
            SegmentedButton<ComicImageMode>(
              segments: [
                ButtonSegment(
                  value: ComicImageMode.fitWidth,
                  icon: const Icon(Icons.width_full),
                  label: Text(l.comicImageFitWidth),
                ),
                ButtonSegment(
                  value: ComicImageMode.fitPage,
                  icon: const Icon(Icons.fit_screen),
                  label: Text(l.comicImageFitPage),
                ),
              ],
              selected: {s.comicImageMode},
              showSelectedIcon: false,
              onSelectionChanged: (v) => update((s) => s.copyWith(comicImageMode: v.first)),
            ),
            _ComicLabel(l.comicImageScale),
            _ComicSliderRow(
              icons: (Icons.zoom_out, Icons.zoom_in),
              value: s.comicImageScale,
              min: 0.5,
              max: 1,
              divisions: 5,
              text: '${(s.comicImageScale * 100).round()}%',
              onChanged: (v) => update((s) => s.copyWith(comicImageScale: (v * 10).round() / 10)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComicLabel extends StatelessWidget {
  const _ComicLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}

class _ComicSliderRow extends StatelessWidget {
  const _ComicSliderRow({
    required this.icons,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.text,
    required this.onChanged,
  });

  final (IconData, IconData) icons;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String text;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icons.$1, size: 20),
      Expanded(
        child: Slider(value: value, min: min, max: max, divisions: divisions, label: text, onChanged: onChanged),
      ),
      Icon(icons.$2, size: 20),
      SizedBox(width: 42, child: Text(text, textAlign: TextAlign.end)),
    ],
  );
}
