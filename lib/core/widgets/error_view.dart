import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../l10n/l10n.dart';
import '../error/exceptions.dart';
import 'paper/paper.dart';

/// Mở trình duyệt; trả về true nếu người dùng bấm "Xong".
Future<bool> openBrowser(BuildContext context, {required String url, required String title, String? hint}) async =>
    await context.push<bool>(Routes.browser(url, title: title, hint: hint)) ?? false;

/// Hiển thị lỗi. Nếu trang cần đăng nhập hoặc xác minh Cloudflare thì có nút
/// mở trình duyệt để người dùng tự làm, xong thì thử lại.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final e = error;
    final (IconData icon, String? label, String? url, String? hint) = switch (e) {
      NetworkUnavailableException() => (Icons.wifi_off_rounded, null, null, null),
      LoginRequiredException() => (Icons.lock_outline, context.l10n.signIn, e.url, context.l10n.signInHint),
      ChallengeRequiredException() => (
        Icons.verified_user_outlined,
        context.l10n.verifyBrowser,
        e.url,
        context.l10n.verifyBrowserHint,
      ),
      _ => (Icons.error_outline, null, null, null),
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PaperSurface(
              style: PaperStyle.sunken,
              seed: icon.codePoint,
              radius: 6,
              child: SizedBox.square(dimension: 64, child: Icon(icon, size: 32, color: context.paper.cinnabarDeep)),
            ),
            const SizedBox(height: 12),
            Text(e.toString(), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            if (label != null && url != null)
              PaperButton(
                icon: const Icon(Icons.open_in_browser),
                label: Text(label),
                onPressed: () async {
                  if (await openBrowser(context, url: url, title: label, hint: hint)) onRetry();
                },
              ),
            const SizedBox(height: 12),
            PaperButton.plain(icon: const Icon(Icons.refresh), label: Text(context.l10n.retry), onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}
