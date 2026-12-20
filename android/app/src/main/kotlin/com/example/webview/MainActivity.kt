package com.example.webview

import com.ryanheise.audioservice.AudioServiceActivity

// AudioServiceActivity (là một FlutterActivity) để nghe truyện chạy nền dùng chung Flutter engine.
//
// Back ở màn gốc: đưa app về nền thay vì đóng Activity (như Android 12+ làm với app mở từ launcher).
// Đóng Activity thì audio_service huỷ Flutter engine, mở lại phải khởi động lại từ đầu:
// mất trạng thái, và flutter_tts kết nối lại dịch vụ TTS bằng lệnh gọi chặn luồng chính
// (isLanguageAvailable trong onInit) có lúc làm app treo ở màn logo / ANR.
class MainActivity : AudioServiceActivity() {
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
