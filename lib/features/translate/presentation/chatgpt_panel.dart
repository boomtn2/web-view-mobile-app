import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/storage/cache_maintenance.dart';
import '../data/chatgpt_translator.dart';

/// WebView chatgpt.com dùng để dịch. Cần nằm trên màn hình (dù rất nhỏ) thì
/// trang mới chạy ổn định; mở rộng ra để đăng nhập hoặc xem ChatGPT làm việc.
class ChatGptPanel extends StatefulWidget {
  const ChatGptPanel({super.key});

  @override
  State<ChatGptPanel> createState() => _ChatGptPanelState();
}

class _ChatGptPanelState extends State<ChatGptPanel> {
  InAppWebViewController? _controller;
  late final ChatGptTranslator _translator = context.read<ChatGptTranslator>();

  // User agent Chrome di động thông thường: một số trang đăng nhập (Google)
  // chặn user agent có dấu hiệu WebView.
  static const _userAgent =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

  @override
  void dispose() {
    final c = _controller;
    if (c != null) _translator.detach(c);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: CacheMaintenance.webView(),
      builder: (_, snapshot) => snapshot.connectionState != ConnectionState.done
          ? const SizedBox.shrink()
          : InAppWebView(
              initialUrlRequest: URLRequest(url: WebUri(ChatGptTranslator.homeUrl)),
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                domStorageEnabled: true,
                thirdPartyCookiesEnabled: true,
                userAgent: _userAgent,
                mediaPlaybackRequiresUserGesture: true,
              ),
              onWebViewCreated: (c) {
                _controller = c;
                _translator.attach(c);
              },
              onLoadStop: (_, _) => _translator.onLoadStop(),
            ),
    );
  }
}
