package com.example.webview

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

// AudioServiceActivity (là một FlutterActivity) để nghe truyện chạy nền dùng chung Flutter engine.
//
// Back ở màn gốc: đưa app về nền thay vì đóng Activity (như Android 12+ làm với app mở từ launcher).
// Đóng Activity thì audio_service huỷ Flutter engine, mở lại phải khởi động lại từ đầu:
// mất trạng thái, và flutter_tts kết nối lại dịch vụ TTS bằng lệnh gọi chặn luồng chính
// (isLanguageAvailable trong onInit) có lúc làm app treo ở màn logo / ANR.
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        val channel = MethodChannel(messenger, "com.example.webview/covers",
            StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue())
        channel.setMethodCallHandler { call, result ->
            if (call.method != "resize") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val data = try {
                CoverThumbnail.encode(call.argument<String>("path") ?: "",
                    call.argument<Int>("width") ?: 0, call.argument<Int>("height") ?: 0)
            } catch (_: Exception) {
                null
            }
            result.success(data)
        }
    }

    // Android 13+ (Back của hệ thống khi Flutter không còn trang để quay lại): hệ thống gọi
    // finishAfterTransition() nếu app không được mở từ launcher (từ thông báo, app khác...).
    override fun finishAfterTransition() {
        if (isTaskRoot) moveTaskToBack(true) else super.finishAfterTransition()
    }

    // Android cũ hơn: Flutter nhận Back, hết trang thì gọi SystemNavigator.pop tới đây.
    override fun popSystemNavigator(): Boolean {
        if (!isTaskRoot) return false
        moveTaskToBack(true)
        return true
    }
}
