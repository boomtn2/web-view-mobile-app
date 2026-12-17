# Plugin nguồn truyện

Mỗi trang web truyện là một **plugin**. Plugin không chứa code Dart, chỉ gồm
`plugin.json` (thông tin trang) và vài file `.js`. App mở trang trong WebView
ngầm rồi chạy các script này để đọc dữ liệu, nên thêm trang mới không cần
build lại app.

> Giao cho AI viết plugin? Đưa nó file [AGENTS.md](AGENTS.md): quy tắc, hợp đồng dữ liệu, khung mẫu
> và cách tự kiểm tra (`flutter test test/plugins_bundle_test.dart`).

## Kho plugin

Kho là một thư mục đặt trên web (ví dụ GitHub, dùng link `raw`):

```
index.json
wikicv/plugin.json, lib.js, book_list.js, ...
novel543/plugin.json, ...
```

`index.json`:

```json
{
  "name": "Tên kho",
  "plugins": [
    { "id": "wikicv", "name": "WikiCV", "version": 1, "language": "vi",
      "description": "…", "url": "wikicv/plugin.json" }
  ]
}
```

`url` có thể là đường dẫn tương đối (so với `index.json`) hoặc URL đầy đủ.
`version` phải khớp với `plugin.json`; tăng nó lên thì app hiện nút **Cập nhật**.

Trong app: **Quản lý plugin → ⋮ → Thêm kho plugin**, dán link `index.json`.
Có thể cài một plugin lẻ bằng **Cài từ URL plugin.json**.

Thư mục này cũng được đóng vào app (assets) làm "kho có sẵn"; các plugin
trong đó được cài tự động ở lần chạy đầu tiên.

## plugin.json

| Trường | Bắt buộc | Ý nghĩa |
|---|---|---|
| `id` | ✓ | a-z, 0-9, `_`, `-`. Duy nhất. |
| `name` | ✓ | Tên hiển thị. |
| `baseUrl` | ✓ | Trang chủ, ví dụ `https://wikicv.org`. |
| `version` | | Số nguyên, mặc định 1. |
| `api` | | Phiên bản định dạng; hiện là 1. App từ chối plugin có `api` mới hơn. |
| `language` | | `vi` (convert) hoặc `zh` (tiếng Trung): chọn kiểu dịch ChatGPT. |
| `hosts` | | Tên miền thuộc nguồn (tên miền con tự tính). Mặc định lấy từ `baseUrl`. |
| `categories` | | `{ "Tên tab": "URL" }`, theo thứ tự. Mặc định chỉ có trang chủ. |
| `loginUrl` | | Trang đăng nhập (nếu có tài khoản). |
| `loginCookies` | | `{ "from": "URL", "names": ["tên cookie"] }`: đăng nhập ở trang khác, xem [Đăng nhập qua trang khác](#đăng-nhập-qua-trang-khác). |
| `searchUrl` | | URL tìm kiếm có `{query}`. Không có thì dùng script `search`. |
| `searchHint` | | Gợi ý trong ô tìm kiếm. |
| `searchFilters` | | Bộ lọc tìm kiếm (thể loại, tag…), xem [Tìm theo bộ lọc](#tìm-theo-bộ-lọc). |
| `links` | | `{ "book": regex, "chapter": regex, "list": regex }` khớp với path của URL: link người dùng dán vào (Tủ sách → +) mở đúng màn truyện / đọc chương / danh sách. Không khớp: coi là trang truyện. |
| `limits` | | `{ "chapterPages": 10, "tocPages": 50 }`: giới hạn số trang đi qua. |
| `audio` | | `true` nếu là truyện audio (chương là file mp3…), xem [Truyện audio](#truyện-audio). |
| `scripts` | ✓ | `{ "vai trò": "tên file.js" }`, xem dưới. |

## Script

Mỗi file là **thân của một hàm async** chạy trong trang đang mở; trả về
`JSON.stringify({...})` (hoặc trả thẳng object). Trước mỗi script, app ghép
sẵn các hàm `abs(href)`, `txt(el)`, `sleep(ms)`, `waitFor(fn, ms)`, `meta(name)`
và nội dung `lib` của plugin. Tên file chỉ gồm chữ, số, `_ - .` và đuôi `.js`.

| Vai trò | Bắt buộc | Chạy ở trang | Trả về |
|---|---|---|---|
| `lib` | | (ghép vào mọi script) | Hàm/hằng dùng chung. |
| `bookList` | ✓ | danh sách / kết quả tìm | `{ sections: [{ title, viewAllUrl, books: [BookSummary] }], nextPageUrl, loginRequired }` |
| `search` | | `baseUrl/` · tham số `query` | `{ ok, url }`: có `url` thì app mở nó; `url` rỗng thì app chạy `searchSubmit`. |
| `searchSubmit` | đi cùng `search` | `baseUrl/` · `query` | Gửi form (trang sẽ chuyển). |
| `bookDetail` | ✓ | trang truyện | `{ url, title, coverUrl, author, status, hanViet, updatedAt, latest, description, firstChapterUrl, index: { chapters, pages }, tocUrl, loginRequired }` |
| `toc` | | `tocUrl` (nếu `bookDetail` trả) | `{ chapters: [ChapterRef], nextPageUrl }`; app đi hết các trang. |
| `tocPage` | | trang truyện · `start`, `size` | `{ chapters, pages }` khi mục lục chia trang kiểu `index.pages`. |
| `chapter` | ✓ | trang chương | Xem dưới. |

`BookSummary`: `{ url, title, author, coverUrl, status, tag, views }`.
`ChapterRef`: `{ title, url, volume, audioUrl }` (`audioUrl` chỉ dùng cho truyện audio).
`pages`: `[{ start, size, active }]`.

`chapter` trả về:

```js
{
  title, bookTitle, paragraphs: ['…'], nextUrl, prevUrl, bookUrl, loginRequired,
  audioUrl,             // truyện audio: link file âm thanh của chương (paragraphs được để trống)
  // Chương chia nhiều trang (không bắt buộc):
  nextPageUrl,          // trang tiếp theo của chương này: app mở và nối nội dung
  nextPageSameChapter,  // true nếu chắc chắn nextPageUrl cùng chương
  chapterKey,           // khoá so sánh; trang sau khác khoá => đó là chương sau
  chapterUrl,           // URL đầu chương của trang hiện tại
}
```

`loginRequired: true` khiến app hiện nút đăng nhập (mở `loginUrl`). Trang có
Cloudflare được app tự chờ; không qua được thì app mở trình duyệt cho người
dùng xác minh.

## Đăng nhập qua trang khác

Có trang dùng chung tài khoản với một trang khác và tự đăng nhập không được
(ví dụ WikiCV dùng tài khoản diễn đàn forum.dichtienghoa.com). Khi đó cho
`loginUrl` trỏ tới trang đăng nhập kia và khai báo cookie cần chép:

```json
"loginUrl": "https://forum.dichtienghoa.com/login",
"loginCookies": { "from": "https://forum.dichtienghoa.com/", "names": ["express.sid"] }
```

Trước mỗi lần tải trang của plugin, app đọc các cookie trong `names` của
trang `from` (đọc được cả cookie HttpOnly), giải mã URL giá trị (`s%3A…` →
`"s:…"`, trong dấu nháy kép giống cookie trình duyệt tạo) rồi đặt cho `baseUrl` (HttpOnly,
Secure). Cookie của `baseUrl` chỉ bị ghi đè khi giá trị
khác đi (đăng nhập lại, đổi tài khoản).

## Tìm theo bộ lọc

Trang có form tìm kiếm nâng cao (tình trạng, thể loại, tag…) khai báo sẵn các
lựa chọn trong `searchFilters`. App hiện nút lọc ở màn Khám phá / Tìm kiếm,
dựng URL từ các lựa chọn rồi tải trang bằng script `bookList` (có phân trang,
báo cần đăng nhập như danh sách thường).

```json
"searchFilters": {
  "url": "https://wikicv.org/tim-kiem?qs=1&tf=0",
  "query": "q",
  "groups": [
    { "key": "genre", "title": "Loại hình", "options": [["Tình cảm", "5794…a2"], ["Tiên hiệp", "…"]] },
    { "key": "tag", "title": "Tag", "exclude": "ntag",
      "sections": [{ "title": "Thế giới", "options": [["Dị thế", "…"]] }] },
    { "key": "tc", "title": "Độ dài (chương)", "single": true, "options": [["1 - 20", "1"]] }
  ]
}
```

- `url`: URL gốc, có thể kèm tham số cố định. `query`: tên tham số từ khoá
  (bỏ đi nếu trang không tìm theo chữ).
- Mỗi nhóm: `key` là tên tham số; `options` là các cặp `[nhãn, giá trị]`, hoặc
  `sections` để chia nhóm dài thành các mục gập lại được (có ô tìm, gõ không
  dấu cũng ra). Chọn nhiều giá trị thì lặp tham số: `genre=a&genre=b`.
- `single: true`: chỉ chọn một (hoặc "Bất kỳ" = không gửi tham số).
- `exclude`: tên tham số cho giá trị bị loại trừ; người dùng chạm lần hai để
  loại (`ntag=…`).

Bản plugin đi kèm app (kho `asset:`) tự được cập nhật khi app mang
`version` mới hơn.

## Truyện audio

Với trang mà mỗi chương là một file âm thanh (mp3, m4a, aac… phát trực tuyến),
app phát cả mục lục thành **danh sách phát**: hết bài tự sang bài sau, tua,
đổi tốc độ, điều khiển trên thông báo / màn hình khoá / tai nghe, lưu chỗ
nghe dở trong tab Lịch sử → Nghe.

Link âm thanh lấy theo thứ tự:

1. `audioUrl` của từng chương trong mục lục (`bookDetail`, `toc`, `tocPage`)
   nếu trang liệt kê sẵn link. Nhanh nhất: không phải mở từng trang chương.
2. Nếu không có, ngay trước khi phát một bài app mở trang chương và lấy
   `audioUrl` từ script `chapter`. Link tương đối được tính theo trang chương.

Đặt `"audio": true` trong `plugin.json` để trang truyện hiện nút **Nghe cả
danh sách** và chạm vào chương thì phát (thay vì mở trình đọc). Không đặt cờ
mà mục lục có `audioUrl` thì app cũng tự nhận ra. Chương chữ có kèm
`audioUrl` thì trình đọc hiện nút **Nghe truyện** để nghe bản âm thanh.

Khi tải file, app gửi kèm trang chương làm `Referer` (nhiều trang chặn tải
file từ nơi khác). Nếu link mp3 có hạn dùng (token), đừng trả trong mục lục mà
để script `chapter` lấy lúc phát.

Ví dụ `chapter.js`:

```js
await waitFor(() => document.querySelector('audio source, audio[src]'), 8000);
const a = document.querySelector('audio source') || document.querySelector('audio');
return JSON.stringify({
  title: txt(document.querySelector('h1')),
  bookTitle: txt(document.querySelector('.breadcrumb a:last-of-type')),
  paragraphs: [],
  audioUrl: a ? abs(a.getAttribute('src')) : null,
  nextUrl: abs(document.querySelector('a.next')?.getAttribute('href')),
  prevUrl: abs(document.querySelector('a.prev')?.getAttribute('href')),
});
```

Bản debug có sẵn nguồn **Truyện mẫu (offline)** với truyện "Truyện Audio
Mẫu" để thử.

## Thử plugin

1. Đặt thư mục kho lên web (hoặc chạy `npx http-server plugins` trong mạng LAN).
2. Trong app: **Cài từ URL plugin.json**.
3. Sửa script, tăng `version`, bấm **Cập nhật**.
