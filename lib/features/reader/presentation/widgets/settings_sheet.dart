import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/paper_palette.dart';
import '../../../../core/widgets/lazy_list.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/reader_settings.dart';
import '../reader_settings_cubit.dart';
import 'reader_style.dart';

/// Mở bảng chỉnh giao diện đọc. Thay đổi áp dụng ngay khi kéo.
Future<void> showReaderSettingsSheet(BuildContext context) {
  final cubit = context.read<ReaderSettingsCubit>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => BlocProvider.value(value: cubit, child: const _SettingsSheet()),
  );
}

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<ReaderSettingsCubit>().state;
    final update = context.read<ReaderSettingsCubit>().update;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: lazyList(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          rows: [
            (context) => _Label(context.l10n.readingMode),
            (context) => SegmentedButton<ReaderMode>(
              segments: [
                for (final m in ReaderMode.values)
                  ButtonSegment(value: m, icon: Icon(m.icon), label: Text(context.l10n.readerModeName(m.name))),
              ],
              selected: {s.mode},
              showSelectedIcon: false,
              onSelectionChanged: (v) => update((s) => s.copyWith(mode: v.first)),
            ),
            (context) => _Label(context.l10n.background),
            (context) => SizedBox(
              height: 64,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: ReaderTheme.all.length,
                itemBuilder: (_, index) {
                  final t = ReaderTheme.all[index];
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _ThemeSwatch(
                      theme: t,
                      selected: t.id == s.theme.id,
                      onTap: () => update((s) => s.copyWith(theme: t)),
                    ),
                  );
                },
              ),
            ),
            (context) => _Label(context.l10n.fontSize),
            (context) => _SliderRow(
              icons: (Icons.text_decrease, Icons.text_increase),
              value: s.fontSize,
              min: 12,
              max: 40,
              divisions: 28,
              text: s.fontSize.round().toString(),
              onChanged: (v) => update((s) => s.copyWith(fontSize: v.roundToDouble())),
            ),
            (context) => _Label(context.l10n.lineHeight),
            (context) => _SliderRow(
              icons: (Icons.density_small, Icons.density_large),
              value: s.lineHeight,
              min: 1.1,
              max: 2.6,
              divisions: 15,
              text: s.lineHeight.toStringAsFixed(1),
              onChanged: (v) => update((s) => s.copyWith(lineHeight: (v * 10).round() / 10)),
            ),
            (context) => _Label(context.l10n.paragraphSpacing),
            (context) => _SliderRow(
              icons: (Icons.format_line_spacing, Icons.format_line_spacing),
              value: s.paragraphSpacing,
              min: 0,
              max: 32,
              divisions: 16,
              text: s.paragraphSpacing.round().toString(),
              onChanged: (v) => update((s) => s.copyWith(paragraphSpacing: v.roundToDouble())),
            ),
            (context) => _Label(context.l10n.sideMargins),
            (context) => _SliderRow(
              icons: (Icons.format_indent_decrease, Icons.format_indent_increase),
              value: s.horizontalPadding,
              min: 4,
              max: 48,
              divisions: 22,
              text: s.horizontalPadding.round().toString(),
              onChanged: (v) => update((s) => s.copyWith(horizontalPadding: v.roundToDouble())),
            ),
            (context) => _Label(context.l10n.dim),
            (context) => _SliderRow(
              icons: (Icons.brightness_high, Icons.brightness_low),
              value: s.dim,
              min: 0,
              max: 0.8,
              divisions: 16,
              text: '${(s.dim * 100).round()}%',
              onChanged: (v) => update((s) => s.copyWith(dim: v)),
            ),
            (context) => _Label(context.l10n.font),
            (context) => Wrap(
              spacing: 8,
              children: [
                for (final f in ReaderFont.all)
                  ChoiceChip(
                    label: Text(context.l10n.readerFontName(f.id), style: TextStyle(fontFamily: f.family)),
                    selected: f.id == s.font.id,
                    onSelected: (_) => update((s) => s.copyWith(font: f)),
                  ),
              ],
            ),
            (context) => const SizedBox(height: 8),
            (context) => _Switch(context.l10n.justify, s.justify, (v) => update((s) => s.copyWith(justify: v))),
            (context) => _Switch(context.l10n.indent, s.indent, (v) => update((s) => s.copyWith(indent: v))),
            (context) => _Switch(
              context.l10n.tapToTurn,
              s.tapToTurn,
              (v) => update((s) => s.copyWith(tapToTurn: v)),
              subtitle: context.l10n.tapToTurnSubtitle,
            ),
            (context) =>
                _Switch(context.l10n.fullscreen, s.fullscreen, (v) => update((s) => s.copyWith(fullscreen: v))),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Text(text, style: Theme.of(context).textTheme.labelLarge),
  );
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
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
      Icon(icons.$1, size: 18),
      Expanded(
        child: Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          label: text,
          onChanged: onChanged,
        ),
      ),
      Icon(icons.$2, size: 22),
      SizedBox(width: 44, child: Text(text, textAlign: TextAlign.end)),
    ],
  );
}

class _Switch extends StatelessWidget {
  const _Switch(this.title, this.value, this.onChanged, {this.subtitle});

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    value: value,
    onChanged: onChanged,
  );
}

class _ThemeSwatch extends StatelessWidget {
  const _ThemeSwatch({required this.theme, required this.selected, required this.onTap});

  final ReaderTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 64,
        decoration: BoxDecoration(
          color: theme.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? accent : context.paper.cut.withValues(alpha: 0.4),
            width: selected ? 3 : 1,
          ),
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(4),
        // Ô cố định 64×64: chữ hệ thống to thì thu nhỏ cho vừa thay vì tràn.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Aa',
                style: TextStyle(color: theme.text, fontSize: 18, fontWeight: FontWeight.w600),
              ),
              Text(context.l10n.readerThemeName(theme.id), style: TextStyle(color: theme.text, fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }
}
