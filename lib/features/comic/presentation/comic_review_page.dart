import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/cached_image.dart';
import '../../../l10n/l10n.dart';
import '../../audiobook/presentation/audio_book_player.dart';
import '../../reader/presentation/reader_settings_cubit.dart';
import '../../source/domain/book.dart';
import '../../translate/data/mirai_translator.dart';
import '../../tts/data/sherpa/sherpa_voices.dart';
import '../../tts/presentation/tts_player.dart';
import '../data/comic_archive.dart';
import '../data/comic_preview.dart';
import '../domain/comic_review.dart';
import 'comic_translate_cubit.dart';
import 'comic_view.dart';

class ComicReviewPage extends StatefulWidget {
  const ComicReviewPage({
    super.key,
    required this.chapter,
    required this.language,
    this.live,
    this.archive,
    this.dialogue = false,
  });
  final ChapterContent chapter;
  final String language;
  final ComicTranslateCubit? live;
  final ComicArchive? archive;
  final bool dialogue;
  @override
  State<ComicReviewPage> createState() => _ComicReviewPageState();
}

class _ComicReviewPageState extends State<ComicReviewPage> {
  late final TtsPlayer player;
  late String voice;
  late bool dialogue;
  ComicReview? model;
  List<ComicLine> summary = const [];
  List<ComicLine> get cues => dialogue ? model?.dialogue ?? const [] : summary;
  bool busy = true;
  int cursor = 0;
  double? progress;
  Object? error;
  bool get mine => player.state.reviewVoice != null && player.state.chapterUrl == widget.chapter.url;
  StreamSubscription<ComicTranslateState>? subscription;

  @override
  void initState() {
    super.initState();
    player = context.read<TtsPlayer>();
    dialogue = widget.dialogue;
    final selected = player.state.prefs.voices['vi']?['name'];
    voice =
        sherpaVoiceCatalog.where((v) => v.bundled && v.id == selected).firstOrNull?.id ??
        sherpaVoiceCatalog.firstWhere((v) => v.bundled).id;
    if (widget.live?.state.running ?? false) {
      subscription = widget.live!.stream.where((s) => !s.running).take(1).listen((_) {
        if (mounted) unawaited(load());
      });
    } else {
      unawaited(load());
    }
  }

  Future<void> load() async {
    try {
      final ch = widget.chapter;
      final archive = widget.archive ?? await ComicArchive.find(ch.url);
      final live = widget.live?.state;
      final m = ComicReview(ch, {
        ...?archive?.pages,
        if (live != null && live.chapterUrl == ch.url) ...live.pages,
      }, archive?.language ?? widget.language);
      final saved = await m.cached();
      if (!mounted) return;
      model = m;
      summary = saved ?? const [];
      error = live?.error;
    } catch (e) {
      error = e;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> prepare() async {
    setState(() {
      busy = true;
      error = null;
      cursor = 0;
    });
    if (mine) await player.stop();
    if (!mounted) return;
    await widget.live!.translate(widget.chapter, widget.language);
    if (mounted) await load();
  }

  Future<void> generate() async {
    setState(() {
      busy = true;
      error = null;
      progress = null;
    });
    try {
      if (mine) await player.stop();
      if (!mounted) return;
      final provider = context.read<ReaderSettingsCubit>().state.translateEngine.api;
      final result = await model!.generate(
        (prompt, images) => provider.request({'text': prompt, 'images': images}, (_) {}, () => !mounted),
        () => !mounted,
        preview: (url) => comicPreview(url, widget.chapter.url),
        progress: (done, total) {
          if (mounted) setState(() => progress = done / total);
        },
      );
      if (!mounted) return;
      setState(() {
        summary = result;
        cursor = 0;
      });
      await play();
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> play() async {
    if (mine && player.state.status != TtsStatus.error) return player.toggle();
    final audio = context.read<AudioBookPlayer>();
    if (audio.state.playing) await audio.pause();
    if (!mounted || cues.isEmpty) return;
    final start = cursor;
    setState(() => cursor = 0);
    await player.startReview(widget.chapter, [for (final c in cues) c.text], voice, fromParagraph: start);
  }

  Future<void> seek(int index) async {
    if (index < 0 || index >= cues.length) return;
    if (mine) {
      await player.seekReview(index);
    } else {
      setState(() => cursor = index);
    }
  }

  @override
  void dispose() {
    unawaited(subscription?.cancel());
    if (mine) unawaited(player.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final providerName = context.select((ReaderSettingsCubit c) => c.state.translateEngine.apiName);
    final state = context.watch<TtsPlayer>().state;
    final active = mine;
    final locked = busy || active && state.status == TtsStatus.loading;
    final list = cues;
    final index = list.isEmpty ? 0 : (active ? state.paragraph : cursor).clamp(0, list.length - 1);
    final cue = list.isEmpty ? null : list[index];
    final ready = model?.complete ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.chapter.title.isEmpty ? l.chapterReview : widget.chapter.title,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          PopupMenuButton<String>(
            initialValue: voice,
            enabled: !locked,
            onSelected: (v) async {
              final resume = mine && state.playing;
              if (mine) await player.stop();
              if (!mounted) return;
              setState(() {
                voice = v;
                cursor = index;
              });
              if (resume) await play();
            },
            itemBuilder: (_) => [
              for (final v in sherpaVoiceCatalog)
                if (v.bundled) PopupMenuItem(value: v.id, child: Text(v.name)),
            ],
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [Text(sherpaVoiceById(voice)!.name), const Icon(Icons.arrow_drop_down)]),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: false, label: Text(l.comicRecap)),
                  ButtonSegment(value: true, label: Text(l.comicDialogue)),
                ],
                selected: {dialogue},
                onSelectionChanged: locked
                    ? null
                    : (s) async {
                        if (mine) await player.stop();
                        if (mounted) {
                          setState(() {
                            dialogue = s.first;
                            cursor = 0;
                            error = null;
                          });
                        }
                      },
              ),
            ),
            if (locked) LinearProgressIndicator(value: busy ? progress : null),
            Expanded(
              child: !dialogue && (cue == null || model?.legacy == true)
                  ? Center(
                      child: busy
                          ? const CircularProgressIndicator()
                          : Padding(
                              padding: const EdgeInsets.all(28),
                              child: Text(l.comicSelectScenes, textAlign: TextAlign.center),
                            ),
                    )
                  : cue == null
                  ? Center(
                      child: busy
                          ? const CircularProgressIndicator()
                          : Text(l.reviewNeedsText, textAlign: TextAlign.center),
                    )
                  : GestureDetector(
                      onHorizontalDragEnd: locked
                          ? null
                          : (d) {
                              final v = d.primaryVelocity ?? 0;
                              if (v.abs() > 120) unawaited(seek(index + (v < 0 ? 1 : -1)));
                            },
                      child: dialogue && cue is ComicCue
                          ? _Frame(cue: cue, referer: widget.chapter.url)
                          : AnimatedSwitcher(
                              duration: const Duration(milliseconds: 340),
                              transitionBuilder: (child, animation) => SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, 1),
                                  end: Offset.zero,
                                ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
                                child: child,
                              ),
                              child: ComicReviewStrip(
                                key: ValueKey((cue.pageIndex, cue.lastPage)),
                                urls: widget.chapter.images.sublist(cue.pageIndex, cue.lastPage + 1),
                                aspectRatios: model?.aspectRatios ?? const {},
                                referer: widget.chapter.url,
                                player: player,
                                paragraph: index,
                                playing: active && state.playing,
                              ),
                            ),
                    ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .32),
              child: SingleChildScrollView(
                key: ValueKey((dialogue, index)),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Column(
                  children: [
                    if (cue != null)
                      Text(
                        cue.lastPage == cue.pageIndex
                            ? l.comicScenePage(cue.pageIndex + 1, widget.chapter.images.length)
                            : '${cue.pageIndex + 1}–${cue.lastPage + 1} / ${widget.chapter.images.length}',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    if (error != null || active && state.message != null)
                      Text('${error ?? state.message}', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    if (dialogue && !ready && !busy && widget.live != null)
                      OutlinedButton(onPressed: prepare, child: Text(l.comicPrepare(providerName))),
                    if (list.isNotEmpty)
                      Text(
                        list[index].text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 18, height: 1.4),
                      ),
                    if (!dialogue && model != null && (list.isEmpty || model!.legacy)) ...[
                      FilledButton.icon(
                        onPressed: locked ? null : generate,
                        icon: const Icon(Icons.auto_awesome),
                        label: Text(l.reviewGenerate),
                      ),
                      Text(
                        l.comicVisualNotice(providerName),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ] else if (dialogue && !ready && cue != null)
                      Text(l.comicIncomplete),
                  ],
                ),
              ),
            ),
            if (list.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: LinearProgressIndicator(value: (index + 1) / list.length),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('${index + 1} / ${list.length}'),
                  IconButton(
                    tooltip: l.prevParagraph,
                    onPressed: locked || index == 0 ? null : () => seek(index - 1),
                    icon: const Icon(Icons.skip_previous),
                  ),
                  IconButton.filled(
                    tooltip: active && state.playing ? l.pause : l.play,
                    onPressed: locked ? null : play,
                    icon: Icon(active && state.playing ? Icons.pause : Icons.play_arrow),
                  ),
                  IconButton(
                    tooltip: l.nextParagraph,
                    onPressed: locked || index == list.length - 1 ? null : () => seek(index + 1),
                    icon: const Icon(Icons.skip_next),
                  ),
                  IconButton(
                    tooltip: l.stop,
                    onPressed: active
                        ? () async {
                            await player.stop();
                            if (mounted) setState(() => cursor = 0);
                          }
                        : null,
                    icon: const Icon(Icons.stop),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ComicReviewStrip extends StatefulWidget {
  const ComicReviewStrip({
    super.key,
    required this.urls,
    required this.referer,
    required this.player,
    required this.paragraph,
    required this.playing,
    this.aspectRatios = const {},
  });
  final List<String> urls;
  final Map<String, double> aspectRatios;
  final String referer;
  final TtsPlayer player;
  final int paragraph;
  final bool playing;
  @override
  State<ComicReviewStrip> createState() => _ComicReviewStripState();
}

class _ComicReviewStripState extends State<ComicReviewStrip> {
  final controller = ScrollController();
  Timer? timer;
  @override
  void initState() {
    super.initState();
    sync();
  }

  @override
  void didUpdateWidget(ComicReviewStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playing != widget.playing) sync();
  }

  void sync() {
    timer?.cancel();
    if (!widget.playing) return;
    timer = Timer.periodic(const Duration(milliseconds: 32), (_) {
      if (!controller.hasClients || !controller.position.hasContentDimensions) return;
      final state = widget.player.state;
      if (!state.playing || state.paragraph != widget.paragraph) return;
      final clip = widget.player.engine.clipProgress;
      if (clip == null) return;
      final extent = controller.position.maxScrollExtent;
      if (extent <= 0) return;
      var first = state.index, last = first;
      while (first > 0 && state.chunks[first - 1].paragraph == widget.paragraph) {
        first--;
      }
      while (last + 1 < state.chunks.length && state.chunks[last + 1].paragraph == widget.paragraph) {
        last++;
      }
      final fraction = (state.index - first + clip) / (last - first + 1);
      final target = extent * ((fraction - .05) / .87).clamp(0.0, 1.0);
      if ((controller.offset - target).abs() > .4) controller.jumpTo(target);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xff161515),
    child: LayoutBuilder(
      builder: (context, c) {
        final urls = widget.urls;
        final ratios = widget.aspectRatios;
        final known = urls.every(ratios.containsKey);
        final height = known ? urls.fold<double>(0, (total, url) => total + c.maxWidth / ratios[url]!) : c.maxHeight;
        final inset = height < c.maxHeight ? (c.maxHeight - height) / 2 : 0.0;
        return ListView.builder(
          controller: controller,
          physics: widget.playing ? const NeverScrollableScrollPhysics() : const ClampingScrollPhysics(),
          padding: EdgeInsets.symmetric(vertical: inset),
          itemCount: urls.length,
          itemExtentBuilder: known ? (i, _) => c.maxWidth / ratios[urls[i]]! : null,
          itemBuilder: (_, i) {
            final url = urls[i];
            return Image(
              image: CachedNetworkImage(url, headers: {'Referer': widget.referer}),
              fit: BoxFit.fitWidth,
              frameBuilder: (_, child, frame, _) => frame == null && !known ? SizedBox(height: c.maxHeight) : child,
              errorBuilder: (_, _, _) =>
                  const SizedBox(height: 96, child: Icon(Icons.broken_image_outlined, color: Colors.white)),
            );
          },
        );
      },
    ),
  );
}

class _Frame extends StatelessWidget {
  const _Frame({required this.cue, required this.referer});
  final ComicCue cue;
  final String referer;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final target = cue.frame(constraints.biggest);
      return ColoredBox(
        color: const Color(0xff161515),
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedPositioned.fromRect(
                key: ValueKey(cue.pageIndex),
                rect: target,
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeInOut,
                child: LayoutBuilder(
                  builder: (context, c) {
                    final size = c.biggest;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        Image(
                          image: CachedNetworkImage(cue.page.url, headers: {'Referer': referer}),
                          fit: BoxFit.fill,
                          errorBuilder: (_, _, _) =>
                              const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white)),
                        ),
                        if (cue.bubble.translation?.isNotEmpty ?? false)
                          Positioned.fromRect(
                            rect: overlayRect(cue.bubble, size),
                            child: ComicBubbleOverlay(bubble: cue.bubble),
                          ),
                        Positioned.fromRect(
                          rect: overlayRect(cue.bubble, size).inflate(4),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border.all(color: const Color(0xffea994d), width: 2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
