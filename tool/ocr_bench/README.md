# Đo tiền xử lý ảnh OCR trên Android

Hai chương trình nhận cùng dữ liệu JPEG hoặc PNG trong cache của app. Không gửi ảnh ra ngoài máy. Rust chỉ dùng khi đo, không liên kết vào APK. Chạy trên máy ảo thử nghiệm có sẵn dữ liệu. Bản đo Flutter thay thế tạm thời app debug và hiện màn hình trống trong khi đo.

## Cách chạy

Ví dụ với PowerShell, Android SDK, NDK, cargo-ndk và Rust target x86_64-linux-android. Chạy từ thư mục gốc dự án. Chọn tên file thật từ cache, ưu tiên một ảnh dài và một ảnh thường. Để so sánh đúng kích thước, dùng ảnh không xoay EXIF và chiều rộng tối đa 2730 px cho trang dài.

```powershell
adb shell run-as com.example.webview ls cache/images
$names = '0123456789abcdef.img,fedcba9876543210.img'
flutter run --debug -t tool/ocr_bench/flutter_bench.dart "--dart-define=OCR_IMAGES=$names"
```

Đọc các dòng `OCR_BENCH`, thoát bằng phím q và chạy lại app bình thường sau khi đo. Giữ cùng chữ ký debug để tránh mất dữ liệu.

```powershell
Push-Location tool/ocr_bench
cargo ndk -t x86_64 build --release --locked
adb push target/x86_64-linux-android/release/ocr_bench /data/local/tmp/webview_ocr_bench
adb shell chmod 700 /data/local/tmp/webview_ocr_bench
foreach ($name in $names.Split(',')) {
  adb shell "run-as com.example.webview cat cache/images/$name | /data/local/tmp/webview_ocr_bench"
}
Pop-Location
flutter run --debug -t lib/main.dart
```

## Đọc kết quả

Bỏ vòng 0 và lấy trung vị 7 vòng còn lại của mỗi cột, đơn vị micro giây.

- `decode_us` gồm giải mã và lấy RGBA. Flutter dùng `toByteData` nên có thể phải đọc ngược từ GPU.
- `tiles_us` gồm cắt các vùng chồng mép và mã hóa PNG theo thứ tự. Ảnh có chiều cao không quá hai lần chiều rộng bỏ qua bước này.
- `preview_us` đo riêng thao tác thu nhỏ toàn ảnh đến cạnh dài tối đa 640 px và mã hóa PNG. Đây là mẫu đo resize, trong app chỉ một số vùng chữ được cắt để kiểm tra.
- `bytes` là tổng số byte PNG của các phần và ảnh thu nhỏ.

Không bao gồm đọc file, ghi file tạm, cầu nối Dart–Rust hay nhận dạng ML Kit. Chất lượng lọc, thuật toán nén và đường đi bộ nhớ khác nhau. Bản Flutter debug trên máy ảo và bản Rust release chỉ giúp chọn bước cần thử tiếp. Trước khi tích hợp, cần so sánh trên Android ARM64 với Flutter profile, đo cả bộ nhớ đỉnh, thời gian toàn trang và độ chính xác OCR.
