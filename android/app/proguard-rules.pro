# PdfBox-Android (gói read_pdf_text, đọc ebook PDF): bộ giải mã JPEG2000 là tuỳ chọn, không có trong app.
-dontwarn com.gemalto.jp2.**
# PdfBox nạp font, bảng mã bằng tên lớp / tài nguyên: giữ nguyên để R8 không cắt mất.
-keep class com.tom_roush.pdfbox.** { *; }
-keep class com.tom_roush.fontbox.** { *; }
-keep class com.tom_roush.harmony.** { *; }

# ML Kit nhận diện chữ (dịch truyện tranh): plugin tham chiếu cả bộ chữ Devanagari mà app
# không đóng gói (chỉ Trung / Nhật / Hàn / Latin).
-dontwarn com.google.mlkit.vision.text.devanagari.**
# ML Kit đăng ký thành phần bằng reflection: R8 đổi tên thì nhận diện chữ báo NullPointerException.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_bundled_common.** { *; }
-keep class com.google_mlkit_text_recognition.** { *; }
-keep class com.google_mlkit_commons.** { *; }

# Room tạo WorkDatabase_Impl qua reflection ngay khi Android khởi động.
-keep class androidx.work.impl.WorkDatabase_Impl {
    public <init>();
}
