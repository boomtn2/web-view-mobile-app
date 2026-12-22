import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/book_cover.dart';
import '../../../core/widgets/lazy_list.dart';
import '../../../l10n/l10n.dart';
import '../../audiobook/presentation/audio_book_player.dart';
import '../../source/domain/book.dart';
import '../../translate/data/mirai_translator.dart';
import '../../tts/data/sherpa/sherpa_voices.dart';
import '../../tts/domain/tts_text.dart';
import '../../tts/presentation/tts_player.dart';
import '../data/illustration.dart';
import '../domain/chapter_review.dart';
import 'reader_settings_cubit.dart';

class ChapterReviewPage extends StatefulWidget {
  const ChapterReviewPage({
    super.key,
    required this.chapter,
    required this.cover,
    required this.translation,
    required this.language,
  });
  final ChapterContent chapter;
  final String? cover;
  final List<String>? translation;
  final String language;
  @override
  State<ChapterReviewPage> createState() => _ChapterReviewPageState();
}

class _ChapterReviewPageState extends State<ChapterReviewPage> {
  late final TtsPlayer player;
  late String voice;
  ChapterReview? review;
  Uint8List? illustration;
  List<String> lines = const [];
  bool busy = true, ai = false;
  Object? error;
  final scroll = ScrollController();
  ChapterContent get chapter => widget.chapter;
  bool get mine => player.state.reviewVoice != null && player.state.chapterUrl == chapter.url;

  @override
  void initState() {
    super.initState();
    player = context.read<TtsPlayer>();
    final selected = player.state.prefs.voices['vi']?['name'];
    voice =
        sherpaVoiceCatalog.where((v) => v.bundled && v.id == selected).firstOrNull?.id ??
        sherpaVoiceCatalog.firstWhere((v) => v.bundled).id;
    unawaited(load());
  }

  Future<void> load() async {
    try {
      final source = chapter.paragraphs;
      final local = widget.translation;
      final model = ChapterReview(chapter.url, source);
      final saved = await model.cached();
      illustration = await ChapterArt(chapter.url).read().catchError((_) => null);
      if (!mounted) return;
      review = model;
      ai = saved != null;
      final vi = local ?? (widget.language == 'vi' || detectSpeechLanguage(source) == 'vi' ? source : const <String>[]);
      lines = saved ?? reviewHighlights(vi);
    } catch (e) {
      error = e;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> generate() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (mine) await player.stop();
      if (!mounted) return;
      final provider = context.read<ReaderSettingsCubit>().state.translateEngine.api;
      final result = await review!.generate(
        (prompt) => provider.request({'text': prompt}, (_) {}, () => !mounted),
        () => !mounted,
      );
      if (!mounted) return;
      setState(() {
        lines = result;
        ai = true;
      });
      if (scroll.hasClients) scroll.jumpTo(0);
      await play();
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> play() async {
    if (mine && player.state.status != TtsStatus.error) {
      await player.toggle();
      return;
    }
    final audio = context.read<AudioBookPlayer>();
    if (audio.state.playing) await audio.pause();
    if (mounted) await player.startReview(chapter, lines, voice);
  }

  @override
  void dispose() {
    if (mine) unawaited(player.stop());
    scroll.dispose();
    super.dispose();
  }

  Widget artwork(BuildContext context) {
    return Row(
      children: [
        if (illustration != null)
          Image.memory(illustration!, width: 112, height: 112, fit: BoxFit.contain, cacheWidth: 336)
        else if (widget.cover?.isNotEmpty ?? false)
          BookCover(url: widget.cover, width: 104, height: 148)
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: CustomPaint(size: const Size(104, 148), painter: _Landscape(chapter.url)),
          ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (chapter.bookTitle.isNotEmpty) Text(chapter.bookTitle, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Text(chapter.title, style: Theme.of(context).textTheme.titleLarge),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final providerName = context.select((ReaderSettingsCubit c) => c.state.translateEngine.apiName);
    final t = context.watch<TtsPlayer>().state;
    final active = mine;
    final loading = busy || active && t.status == TtsStatus.loading;
    final color = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(l.chapterReview)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Expanded(
                  child: CustomScrollView(
                    controller: scroll,
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.all(20),
                        sliver: SliverMainAxisGroup(
                          slivers: [
                            lazySliver([
                              artwork,
                              if (!ai && (review?.source.isNotEmpty ?? false)) ...[
                                (context) => const SizedBox(height: 16),
                                (context) => OutlinedButton.icon(
                                  onPressed: loading ? null : generate,
                                  icon: const Icon(Icons.auto_awesome_outlined),
                                  label: Text(l.reviewGenerate),
                                ),
                                (context) => Text(
                                  l.reviewHostNotice(providerName),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                              (context) => const SizedBox(height: 20),
                              if (lines.isNotEmpty) ...[
                                (context) => Text(
                                  ai ? l.reviewNarration : l.reviewHighlights,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color.primary),
                                ),
                                (context) => const SizedBox(height: 8),
                              ] else if (!busy && error == null)
                                (context) => Text(
                                  review?.source.isEmpty ?? true
                                      ? l.reviewNeedsText
                                      : l.reviewNeedsVietnamese(providerName),
                                ),
                            ]),
                            SliverList.builder(
                              itemCount: lines.length,
                              itemBuilder: (_, i) {
                                final line = lines[i];
                                return Container(
                                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                                  decoration: BoxDecoration(
                                    color: active && t.paragraph == i ? color.primaryContainer : null,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    line,
                                    style: TextStyle(
                                      fontSize: 17,
                                      height: 1.55,
                                      color: active && t.paragraph == i ? color.onPrimaryContainer : null,
                                    ),
                                  ),
                                );
                              },
                            ),
                            lazySliver([
                              if (error != null) (_) => Text('$error', style: TextStyle(color: color.error)),
                              if (active && t.message != null)
                                (_) => Text(t.message!, style: TextStyle(color: color.error)),
                            ]),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (loading)
                  const LinearProgressIndicator()
                else if (active)
                  LinearProgressIndicator(value: t.fraction),
                if (lines.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: DropdownButton<String>(
                            value: voice,
                            isExpanded: true,
                            items: [
                              for (final v in sherpaVoiceCatalog)
                                if (v.bundled) DropdownMenuItem(value: v.id, child: Text(v.name)),
                            ],
                            onChanged: loading
                                ? null
                                : (v) async {
                                    if (v == null) return;
                                    final resume = mine && t.playing;
                                    if (mine) await player.stop();
                                    if (!mounted) return;
                                    setState(() => voice = v);
                                    if (resume) await play();
                                  },
                          ),
                        ),
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          onPressed: loading ? null : play,
                          icon: Icon(active && t.playing ? Icons.pause : Icons.play_arrow),
                          label: Text(active && t.playing ? l.pause : l.listen),
                        ),
                        if (active) IconButton(tooltip: l.stop, onPressed: player.stop, icon: const Icon(Icons.stop)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small, chapter-specific ink landscape for books without artwork.
class _Landscape extends CustomPainter {
  const _Landscape(this.seed);
  final String seed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xfff9dfb7), Color(0xfffff5dd), Color(0xff95b4ae)],
        ).createShader(bounds),
    );
    final sun = Offset(45.0 + seed.hashCode % 34, 34);
    canvas.drawCircle(sun, 15, paint..color = const Color(0xffd16a49));
    const shades = [Color(0xffb5b7a5), Color(0xff829b94), Color(0xff486e6b), Color(0xff244746)];
    for (var layer = 0; layer < 4; layer++) {
      final path = Path()..moveTo(0, size.height);
      for (var i = 0; i <= 12; i++) {
        final x = size.width * i / 12;
        final slope = layer.isEven ? i : 12 - i;
        final y = 42 + layer * 19 + slope * 3 + Object.hash(seed, i, layer) % 13;
        path.lineTo(x, y.toDouble());
      }
      path.lineTo(size.width, size.height);
      canvas.drawPath(path..close(), paint..color = shades[layer]);
    }
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final bird in const [Offset(18, 31), Offset(30, 23), Offset(37, 34)]) {
      canvas.drawPath(
        Path()
          ..moveTo(bird.dx - 4, bird.dy - 2)
          ..relativeQuadraticBezierTo(3, 0, 4, 2)
          ..relativeQuadraticBezierTo(2, -3, 5, -3),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Landscape oldDelegate) => oldDelegate.seed != seed;
}
