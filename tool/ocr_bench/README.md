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

## So sánh ML Kit đọc nguyên trang và từng vùng

Chạy riêng trên Android với bản lưu có ít nhất 12 trang dài đã nhận diện được chữ và còn file ảnh. Chọn mã thư mục 16 ký tự của chương. Lệnh này dùng chung dữ liệu với app debug. Sau khi thấy `TILE_TEST done`, thoát và chạy lại `flutter run --debug -t lib/main.dart`.

```powershell
adb shell run-as com.example.webview ls files/comic_history
flutter run --debug -t tool/ocr_bench/compare_tiles.dart --dart-define=CHAPTER_KEY=0123456789abcdef
```

Vòng -1 làm nóng. 12 vòng sau chọn trang cách đều trong danh sách đủ điều kiện, đổi thứ tự hai cách đo sau mỗi trang. Nếu có ít hơn 12 trang, mẫu có thể lặp. Trang mất file bị bỏ qua. Không ghi vào bản dịch. Mỗi thời gian tính bằng ms, bắt đầu sau khi đã đọc và giải mã ảnh chung, kết thúc sau khi nhóm dòng và lọc nhiễu. Nhánh chia vùng gồm cả mã hóa PNG, ghi file tạm và ghép dòng trùng. Không tính phân tích màu, dịch hay render. Hai nhánh đều dùng ML Kit, không dùng Rust.

Trên máy ảo x86_64, 12 trang tiếng Trung rộng 690 px cho trung vị 102 ms nguyên trang và 329 ms chia vùng. Tổng số nhóm lần lượt là 20 và 21. Chỉ một trang cho chuỗi văn bản theo nhóm trùng hoàn toàn sau khi sắp xếp. Khác biệt có thể do khoảng trắng, phân nhóm hoặc nhận dạng. Cần đối chiếu bản chép tay trước khi đổi cách cắt.
