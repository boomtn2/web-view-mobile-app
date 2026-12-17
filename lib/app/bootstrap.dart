import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

// Phần khởi động dùng chung: chặn lỗi làm sập app, khởi động từng phần an toàn.

/// Chờ [future]; lỗi thì ghi log và trả [fallback].
Future<T> guardInit<T>(String name, Future<T> future, T fallback) async {
  try {
    return await future;
  } catch (e, st) {
    debugPrint('Khởi động "$name" lỗi: $e\n$st');
    return fallback;
  }
}

/// Lỗi không ai bắt (trong widget, trong Future/Stream, từ plugin) chỉ ghi log,
/// không làm sập app; widget lỗi hiện ô báo nhỏ thay vì màn hình xám/đỏ.
void installErrorHandlers() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    if (!kDebugMode) debugPrint('Lỗi giao diện: ${details.exceptionAsString()}\n${details.stack}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Lỗi không được xử lý: $error\n$stack');
    return true; // đã xử lý: không tắt app
  };
  if (!kDebugMode) {
    ErrorWidget.builder = (details) => const _BrokenWidget();
  }
}

class _BrokenWidget extends StatelessWidget {
  const _BrokenWidget();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(8),
      child: Icon(Icons.error_outline, color: Color(0x99B3261E), size: 20, textDirection: TextDirection.ltr),
    ),
  );
}
