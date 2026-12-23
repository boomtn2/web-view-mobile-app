import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ads/ad_config.dart';
import '../core/ads/ad_test_page.dart';
import '../core/widgets/lazy_list.dart';
import '../core/widgets/paper/paper.dart';
import '../features/comic/domain/comic_image_mode.dart';
import '../features/comic/domain/comic_translate_mode.dart';
import '../features/comic/presentation/comic_image_settings_sheet.dart';
import '../features/reader/presentation/illustration_page.dart';
import '../features/reader/presentation/reader_settings_cubit.dart';
import '../features/reader/presentation/widgets/settings_sheet.dart';
import '../features/source/presentation/plugins_cubit.dart';
import '../features/translate/presentation/codex_host_dialog.dart';
import '../features/translate/presentation/engine_picker.dart';
import '../features/translate/presentation/mirai_dialog.dart';
import '../features/tts/presentation/tts_widgets.dart';
import '../l10n/l10n.dart';
import 'locale_cubit.dart';
import 'routes.dart';
import 'theme_mode_cubit.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final locale = context.watch<LocaleCubit>().state;
    final theme = context.watch<ThemeModeCubit>().state;
    final reader = context.watch<ReaderSettingsCubit>().state;
    final sources = context.select((PluginsCubit c) => c.state.sources.length);
    final modes = {
      ComicTranslateMode.current: l.comicTranslateModeCurrent,
      ComicTranslateMode.perBubble: l.comicTranslateModeBubble,
      ComicTranslateMode.fixed500: l.comicTranslateMode500,
    };
    Widget tile(IconData icon, String title, VoidCallback tap, [String? value]) => ListTile(
      leading: Icon(icon, color: context.paper.cinnabar),
      title: Text(title),
      subtitle: value == null ? null : Text(value),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: tap,
    );
    Widget group(String label, int seed, List<Widget> tiles) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 16, 6, 8),
          child: Text(
            label,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: context.paper.cinnabar, fontWeight: FontWeight.bold),
          ),
        ),
        PaperCard(
          seed: seed,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: ListTile.divideTiles(context: context, tiles: tiles).toList(),
          ),
        ),
      ],
    );
    return Scaffold(
      appBar: PaperAppBar(seal: '設', title: Text(l.settings)),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: lazyList(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              rows: [
                (context) => group(l.settingsGeneral, 41, [
                  tile(themeModeIcon(theme), l.themeMode, () => showThemeModePicker(context), switch (theme) {
                    ThemeMode.system => l.themeSystem,
                    ThemeMode.dark => l.themeDark,
                    ThemeMode.light => l.themeLight,
                  }),
                  tile(
                    Icons.language,
                    l.language,
                    () => showLanguagePicker(context),
                    languageNames[locale?.languageCode] ?? l.languageSystem,
                  ),
                  tile(
                    Icons.extension_outlined,
                    l.managePlugins,
                    () => context.push(Routes.plugins),
                    l.quickSourcesCount(sources),
                  ),
                ]),
                (context) => group(l.settingsReading, 42, [
                  tile(
                    Icons.menu_book_outlined,
                    l.readerTitle,
                    () => showReaderSettingsSheet(context),
                    l.readerModeName(reader.mode.name),
                  ),
                  tile(
                    Icons.photo_size_select_large_outlined,
                    l.comicImageSize,
                    () => showComicImageSettingsSheet(context),
                    reader.comicImageMode == ComicImageMode.fitWidth ? l.comicImageFitWidth : l.comicImageFitPage,
                  ),
                  tile(Icons.record_voice_over_outlined, l.voice, () => showTtsSettingsSheet(context)),
                ]),
                (context) => group(l.settingsTranslation, 43, [
                  tile(
                    Icons.auto_awesome_outlined,
                    l.translateEngine,
                    () => showEnginePicker(context),
                    reader.translateEngine.label,
                  ),
                  tile(Icons.forum_outlined, l.settingsComicTranslation, () async {
                    final cubit = context.read<ReaderSettingsCubit>();
                    final choice = await showDialog<ComicTranslateMode>(
                      context: context,
                      builder: (c) => SimpleDialog(
                        title: Text(l.settingsComicTranslation),
                        children: [
                          for (final m in modes.entries)
                            ListTile(
                              leading: Icon(
                                reader.comicTranslateMode == m.key
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                              ),
                              title: Text(m.value),
                              onTap: () => Navigator.pop(c, m.key),
                            ),
                        ],
                      ),
                    );
                    if (choice != null && context.mounted) cubit.update((s) => s.copyWith(comicTranslateMode: choice));
                  }, modes[reader.comicTranslateMode]),
                  tile(Icons.palette_outlined, l.artSettings, () => showIllustrationSettings(context)),
                  tile(Icons.key_outlined, l.miraiSettings, () => showMiraiDialog(context)),
                  tile(Icons.dns_outlined, l.codexSettings, () => showCodexHostDialog(context)),
                ]),
                if (AdConfig.testPlacements && AdConfig.supported)
                  (context) => ListTile(
                    leading: const Icon(Icons.science_outlined),
                    title: Text(l.localeName.startsWith('vi') ? 'Thử quảng cáo' : 'Test ads'),
                    subtitle: const Text('Google AdMob · Test IDs'),
                    onTap: () => Navigator.of(
                      context,
                      rootNavigator: true,
                    ).push(MaterialPageRoute<void>(builder: (_) => const AdTestPage())),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
