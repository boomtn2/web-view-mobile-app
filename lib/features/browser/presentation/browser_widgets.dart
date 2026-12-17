import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/webview/web_error.dart';
import '../../../core/widgets/paper/paper.dart';
import '../../../l10n/l10n.dart';

// Các phần giao diện của [BrowserPage]: tiêu đề, thông báo, lớp báo lỗi, thanh dưới.

class BrowserTitleBlock extends StatelessWidget {
  const BrowserTitleBlock({super.key, required this.title, required this.url});

  final String title;
  final WebUri? url;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    final host = url?.host ?? '';
    final secure = url?.scheme == 'https';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        if (host.isNotEmpty)
          GestureDetector(
            onLongPress: () {
              Clipboard.setData(ClipboardData(text: url.toString()));
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(context.l10n.copiedPageUrl), duration: const Duration(seconds: 2)));
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  secure ? Icons.lock_outline_rounded : Icons.lock_open_rounded,
                  size: 12,
                  color: secure ? Paper.inkFaint : Paper.cinnabar,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    secure ? host : '$host · ${context.l10n.notSecure}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: secure ? Paper.inkFaint : Paper.cinnabar),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

enum BannerTone { info, warning }

class BrowserBanner extends StatelessWidget {
  const BrowserBanner({
    super.key,
    required this.icon,
    required this.tone,
    required this.text,
    this.title,
    this.actionLabel,
    this.onAction,
    this.onClose,
  });

  final IconData icon;
  final BannerTone tone;
  final String? title;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final accent = tone == BannerTone.warning ? Paper.cinnabarDeep : Paper.jadeEdge;
    final title = this.title;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Paper.pageDeep,
          border: Border(
            left: BorderSide(color: accent, width: 4),
            bottom: const BorderSide(color: Paper.edge),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 20, color: accent),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w700, color: Paper.ink),
                    ),
                  Text(text, style: const TextStyle(fontSize: 13, color: Paper.inkSoft)),
                  if (actionLabel != null && onAction != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32)),
                        onPressed: onAction,
                        child: Text(actionLabel!),
                      ),
                    ),
                ],
              ),
            ),
            if (onClose != null)
              IconButton(
                tooltip: context.l10n.hide,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: onClose,
              ),
          ],
        ),
      ),
    );
  }
}

class BrowserErrorOverlay extends StatelessWidget {
  const BrowserErrorOverlay({super.key, required this.error, this.onRetry, this.onBack});

  final WebLoadError error;
  final VoidCallback? onRetry;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final detail = error.detail;
    return ColoredBox(
      color: Paper.page,
      child: Semantics(
        liveRegion: true,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PaperSurface(
                  style: PaperStyle.sunken,
                  seed: error.icon.codePoint,
                  radius: 6,
                  child: SizedBox.square(dimension: 72, child: Icon(error.icon, size: 36, color: Paper.cinnabarDeep)),
                ),
                const SizedBox(height: 18),
                Text(
                  error.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Paper.ink),
                ),
                const SizedBox(height: 8),
                Text(
                  error.message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14.5, height: 1.45, color: Paper.inkSoft),
                ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    if (onRetry != null)
                      PaperButton(
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(context.l10n.retry),
                        onPressed: onRetry,
                      ),
                    if (onBack != null)
                      PaperButton.plain(
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: Text(context.l10n.previousPage),
                        onPressed: onBack,
                      ),
                  ],
                ),
                if (detail != null) ...[
                  const SizedBox(height: 20),
                  SelectableText(
                    context.l10n.errorCode(detail),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, color: Paper.inkFaint),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BrowserSlowNotice extends StatelessWidget {
  const BrowserSlowNotice({super.key, required this.onStop, required this.onDismiss});

  final VoidCallback onStop;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Material(
        color: Paper.ink,
        elevation: 4,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
          child: Row(
            children: [
              const Icon(Icons.network_check_rounded, size: 18, color: Paper.core),
              const SizedBox(width: 10),
              Expanded(
                child: Text(context.l10n.slowLoading, style: const TextStyle(color: Paper.core, fontSize: 13)),
              ),
              TextButton(
                onPressed: onStop,
                style: TextButton.styleFrom(foregroundColor: Paper.gold),
                child: Text(context.l10n.stop),
              ),
              TextButton(
                onPressed: onDismiss,
                style: TextButton.styleFrom(foregroundColor: Paper.core),
                child: Text(context.l10n.keepWaiting),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BrowserBottomBar extends StatelessWidget {
  const BrowserBottomBar({
    super.key,
    required this.canBack,
    required this.canForward,
    required this.loading,
    required this.adBlock,
    required this.blocked,
    required this.onBack,
    required this.onForward,
    required this.onReload,
    required this.onStop,
    required this.onAdBlock,
  });

  final bool canBack;
  final bool canForward;
  final bool loading;
  final bool adBlock;
  final int blocked;
  final VoidCallback onBack;
  final VoidCallback onForward;
  final VoidCallback onReload;
  final VoidCallback onStop;
  final VoidCallback onAdBlock;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Paper.pageLight,
        border: Border(top: BorderSide(color: Paper.edge)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              IconButton(
                tooltip: context.l10n.previousPage,
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: canBack ? onBack : null,
              ),
              IconButton(
                tooltip: context.l10n.nextPage,
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: canForward ? onForward : null,
              ),
              loading
                  ? IconButton(
                      tooltip: context.l10n.stopLoading,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: onStop,
                    )
                  : IconButton(
                      tooltip: context.l10n.reload,
                      icon: const Icon(Icons.refresh_rounded),
                      onPressed: onReload,
                    ),
              IconButton(
                tooltip: adBlock ? context.l10n.adBlockTooltipOn(blocked) : context.l10n.adBlockTooltipOff,
                onPressed: onAdBlock,
                icon: Badge(
                  isLabelVisible: adBlock && blocked > 0,
                  backgroundColor: Paper.jadeEdge,
                  label: Text(blocked > 99 ? '99+' : '$blocked'),
                  child: Icon(
                    adBlock ? Icons.shield_rounded : Icons.shield_outlined,
                    color: adBlock ? Paper.jadeEdge : Paper.inkFaint,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdBlockSheet extends StatelessWidget {
  const AdBlockSheet({
    super.key,
    required this.enabled,
    required this.blocked,
    required this.host,
    required this.onChanged,
  });

  final bool enabled;
  final int blocked;
  final String? host;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final where = host == null || host!.isEmpty ? context.l10n.thisPage : host!;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(enabled ? Icons.shield_rounded : Icons.shield_outlined, color: Paper.jadeEdge, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    enabled
                        ? (blocked > 0 ? context.l10n.adBlockedCount(blocked) : context.l10n.adNoneDetected)
                        : context.l10n.adBlockIsOff,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Paper.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              enabled ? context.l10n.adBlockOnDetail(where) : context.l10n.adBlockOffDetail(where),
              style: const TextStyle(fontSize: 13.5, color: Paper.inkSoft),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: enabled,
              onChanged: onChanged,
              title: Text(context.l10n.adBlock),
              subtitle: Text(context.l10n.adBlockSubtitle),
            ),
          ],
        ),
      ),
    );
  }
}
