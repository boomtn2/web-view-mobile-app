# Đọc truyện (webview)

App Flutter đọc và nghe truyện chữ: lấy truyện từ các trang web qua **plugin nguồn** (script chạy trong
WebView ngầm), nhập ebook trên máy, dịch chương (Codex Host / ChatGPT web), đọc to bằng giọng hệ thống
hoặc giọng Piper chạy trên máy (sherpa-onnx).

## Lệnh hay dùng

```sh
flutter pub get
flutter gen-l10n               # sau khi sửa lib/l10n/*.arb
dart format lib test tool      # độ rộng 120, cấu hình trong analysis_options.yaml
flutter analyze                # phải sạch trước khi commit
flutter test
flutter build apk --release    # build/app/outputs/flutter-apk/app-release.apk
```

## Cấu trúc thư mục

```text
lib/
  main.dart            khởi tạo các kho dữ liệu, rồi runApp
  app/                 App (DI bằng RepositoryProvider/BlocProvider), router, khung tab, bootstrap
  core/                dùng chung, không phụ thuộc feature
    storage/           AppStorage (file JSON trong thư mục app), DiskCache (cache có hạn)
    utils/             background.dart (việc nặng chạy ở isolate riêng), time_ago…
    webview/           WebViewEngine (WebView ngầm chạy script plugin), chặn quảng cáo
    theme/, widgets/   giao diện "giấy" (Paper*) và widget chung
  features/<tên>/
    domain/            model, interface repository, logic thuần Dart (test được không cần Flutter)
    data/              cài đặt repository: file, mạng, WebView, plugin hệ thống
    presentation/      màn hình, widget, Cubit
  l10n/                chuỗi giao diện (app_vi.arb là bản gốc, app_en.arb)
plugins/               plugin nguồn truyện mẫu + index.json (xem plugins/README.md)
tool/                  script phụ trợ (tạo từ điển TTS, chuyển mô hình Piper)
test/
```

Các feature: `library` (tủ sách, lịch sử, màn chính), `explore` (khám phá, tìm, lọc), `book_detail`,
`reader`, `translate`, `tts` (đọc to), `audiobook` (truyện audio), `ebook` (nhập file), `source` (plugin),
`browser` (trình duyệt để đăng nhập / qua Cloudflare).

## Quy ước

- **Phụ thuộc một chiều:** `presentation → domain ← data`; `core` không import `features`. Feature dùng
  feature khác qua domain/Cubit của nó, không với vào `data` của nhau.
- **Trạng thái:** mỗi màn hình đọc dữ liệu từ Cubit (`flutter_bloc`). Widget dùng `context.select` để chỉ
  dựng lại khi đúng phần dữ liệu nó cần đổi.
- **Không chặn luồng giao diện:** đọc/ghi JSON đi qua `AppStorage` (tự chạy ở isolate khi lớn); việc nặng
  khác dùng `Isolate.run` (xem `core/utils/background.dart`, nhập ebook, giải nén giọng đọc). TTS
  sherpa chạy ở isolate riêng (`sherpa_worker.dart`).
- **Không làm sập app:** lỗi không ai bắt được ghi log (`app/bootstrap.dart`); mỗi phần khởi động lỗi thì
  dùng mặc định. Lỗi hiển thị cho người dùng phải qua l10n.
- **Chuỗi giao diện:** không viết cứng; thêm vào `app_vi.arb` và `app_en.arb`, chạy `flutter gen-l10n`.
  Code không có `BuildContext` dùng `tr` (`l10n/l10n.dart`).
- **Màu:** không viết cứng; lấy từ `context.paper` (`PaperColors` ở `core/theme/paper_palette.dart`,
  có bản sáng và tối) hoặc `Theme.of(context).colorScheme`. Painter nhận bảng màu qua tham số.
  Chế độ sáng/tối người dùng chọn nằm ở `app/theme_mode_cubit.dart`.
- **Lint:** `analysis_options.yaml` bật kiểu chặt (strict-casts/inference/raw-types) và các luật về
  future, import tương đối, `final`. Future cố ý không chờ thì bọc `unawaited(...)`.
- Comment và doc viết tiếng Việt, giải thích *tại sao* hơn là *làm gì*.

## Thêm mới

- **Nguồn truyện:** viết plugin (plugin.json + script) theo `plugins/README.md` (giao cho AI: `plugins/AGENTS.md`), thêm vào `index.json`.
  Không cần sửa code Dart. Nguồn đặc biệt viết bằng Dart thì cài `NovelSource` (xem
  `features/ebook/data/local_book_source.dart`) và thêm vào `extraSources` trong `main.dart`.
- **Màn hình:** tạo trong `features/<tên>/presentation/`, khai báo đường dẫn ở `app/routes.dart` và
  `app/router.dart`.
- **Kiểu trang đọc:** thêm file trong `features/reader/presentation/widgets/pages/`, export ở
  `page_views.dart`, thêm giá trị vào `ReaderMode`.
- **Máy dịch:** cài `ChapterTranslator` (`features/translate/data/translator.dart`), thêm vào
  `TranslateEngine`.
- **Giọng đọc HD:** chuyển mô hình Piper bằng `tool/piper_to_sherpa_fp32.py`, tải lên GitHub Release, thêm
  vào danh mục trong `features/tts/data/sherpa/sherpa_voices.dart` (kèm sha256).
