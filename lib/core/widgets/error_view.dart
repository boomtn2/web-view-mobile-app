import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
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
      LoginRequiredException() => (
        Icons.lock_outline,
        'Đăng nhập',
        e.url,
        'Đăng nhập trên trang, xong thì bấm "Xong".',
      ),
      ChallengeRequiredException() => (
        Icons.verified_user_outlined,
        'Xác minh trình duyệt',
        e.url,
        'Làm theo hướng dẫn trên trang (nếu có) đến khi thấy nội dung, rồi bấm "Xong".',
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
              child: SizedBox.square(dimension: 64, child: Icon(icon, size: 32, color: Paper.cinnabarDeep)),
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
            PaperButton.plain(icon: const Icon(Icons.refresh), label: const Text('Thử lại'), onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}
