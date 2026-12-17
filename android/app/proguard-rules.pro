# PdfBox-Android (gói read_pdf_text, đọc ebook PDF): bộ giải mã JPEG2000 là tuỳ chọn, không có trong app.
-dontwarn com.gemalto.jp2.**
# PdfBox nạp font, bảng mã bằng tên lớp / tài nguyên: giữ nguyên để R8 không cắt mất.
-keep class com.tom_roush.pdfbox.** { *; }
-keep class com.tom_roush.fontbox.** { *; }
-keep class com.tom_roush.harmony.** { *; }
