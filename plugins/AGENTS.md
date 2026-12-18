# Quy tắc viết plugin nguồn truyện (dành cho AI)

File này dành cho AI (Claude, ChatGPT, Codex, Copilot…) được giao: **"thêm trang web X làm nguồn truyện"**.
Làm đúng các quy tắc dưới đây thì plugin chạy được ngay, không phải sửa code Dart hay build lại app.
Tài liệu đầy đủ cho người đọc: [README.md](README.md). Plugin mẫu: [novel543/](novel543/) (dò trang
theo dấu hiệu chung, có chương chia trang) và [wikicv/](wikicv/) (có đăng nhập, bộ lọc, mục lục chia trang).

## 1. Kết quả phải giao

1. Thư mục `plugins/<id>/` gồm `plugin.json` và các file `.js`.
2. Một dòng mới trong `plugins/index.json`, `version` và `language` **bằng đúng** `plugin.json`:
   `{ "id": "<id>", "name": "<Tên>", "version": 1, "language": "vi", "url": "<id>/plugin.json" }`
3. Chạy `flutter test test/plugins_bundle_test.dart` và test phải qua. Test kiểm tra: `plugin.json`
   hợp lệ, khớp `index.json`, đủ file script và script đúng cú pháp JS (cần Node.js).
4. Báo lại cho người dùng: trang nào đã kiểm tra thật, trang nào chỉ đoán từ HTML, và những gì chưa làm
   được (tìm kiếm, đăng nhập…).

Sửa plugin đã có thì **tăng `version`** ở cả `plugin.json` và `index.json`. Có tăng thì app mới hiện
nút Cập nhật.

## 2. Khảo sát trang trước khi viết

Không viết selector theo trí nhớ. Hãy tải HTML thật của **5 loại trang** sau và đọc cấu trúc:

| Trang | Cần tìm |
|---|---|
| Trang chủ / thể loại | Khối danh sách truyện; link truyện; ảnh bìa (`src` / `data-src` / `data-original`); link trang sau. |
| Trang truyện | Tên, tác giả, bìa, tình trạng, mô tả; danh sách chương nằm ngay trong trang hay ở trang mục lục riêng. |
| Trang mục lục (nếu có) | Danh sách chương; có chia trang không; chương xếp cũ→mới hay mới→cũ. |
| Trang chương | Khối nội dung; nút chương trước/sau; chương có bị chia nhiều trang không; chữ quảng cáo chen vào. |
| Tìm kiếm | URL dạng `?q=` (GET) hay form POST. |

Ghi lại **mẫu URL** của từng loại, ví dụ `/truyen/<slug>/` và `/truyen/<slug>/chuong-<n>`. Các mẫu này
dùng cho `links` và để lọc link trong script.

Vài điều cần lưu ý khi khảo sát:

- **Nội dung do JS tạo ra:** HTML tải về bằng curl có thể trống. App chạy script trong WebView thật nên
  vẫn đọc được, nhưng script phải `await waitFor(...)` cho tới khi nội dung xuất hiện.
- **Cloudflare** ("Just a moment…"): app tự chờ và tự mở trình duyệt cho người dùng xác minh. Script
  không cần xử lý, chỉ cần ghi chú trong `description`.
- **Không truy cập được trang:** viết plugin theo các dấu hiệu chung (xem mục 6) và nói rõ là chưa kiểm
  tra trên trang thật.

## 3. plugin.json

```json
{
  "id": "vidu",
  "name": "Ví Dụ Truyện",
  "version": 1,
  "api": 1,
  "description": "Một câu mô tả; ghi chú nếu cần đăng nhập / có Cloudflare.",
  "language": "vi",
  "baseUrl": "https://vidu.com",
  "hosts": ["vidu.com"],
  "categories": { "Mới cập nhật": "https://vidu.com/moi", "Hoàn thành": "https://vidu.com/full" },
  "searchUrl": "https://vidu.com/tim-kiem?q={query}",
  "searchHint": "Tên truyện hoặc tác giả",
  "links": { "book": "^/truyen/[^/]+/?$", "chapter": "^/truyen/[^/]+/chuong-", "list": "^/(the-loai|danh-sach)/" },
  "limits": { "chapterPages": 10, "tocPages": 50 },
  "scripts": {
    "lib": "lib.js",
    "bookList": "book_list.js",
    "bookDetail": "book_detail.js",
    "toc": "toc.js",
    "chapter": "chapter.js"
  }
}
```

Luật (app từ chối plugin vi phạm):

- `id`: khớp `^[a-z0-9][a-z0-9_-]{0,63}$`, trùng tên thư mục, không trùng plugin khác.
- `name`, `baseUrl`, `scripts` là bắt buộc. `baseUrl` là http(s), không có `/` ở cuối.
- `api` luôn là `1`.
- `language`: `vi` cho truyện tiếng Việt / convert Hán Việt; `zh` cho truyện chữ Hán. Trường này quyết
  định cách dịch.
- `scripts` bắt buộc có `bookList`, `bookDetail`, `chapter`. Tên file khớp
  `^[A-Za-z0-9_-][A-Za-z0-9_.-]{0,99}\.js$`.
- `search` và `searchSubmit` phải **đi cùng nhau**. Nếu trang tìm kiếm bằng URL GET thì dùng `searchUrl`
  (phải chứa `{query}`) và **không** viết hai script này.
- `categories`: các tab ở màn Khám phá, giữ đúng thứ tự. Mỗi URL được mở rồi đọc bằng `bookList`.
- `links`: regex so với **path** của URL (không gồm tên miền), viết theo cú pháp Dart/JS và nhớ escape
  `\` thành `\\` trong JSON.
- Các trường khác (`loginUrl`, `loginCookies`, `searchFilters`, `audio`): xem [README.md](README.md).
  Chỉ thêm khi trang thật sự cần.

## 4. Môi trường chạy script

- Mỗi file `.js` là **thân của một hàm async**. App mở URL trong WebView, chờ trang tải xong rồi chạy
  script trong trang đó. Được dùng `await` ở cấp ngoài cùng và **phải `return`**, tốt nhất là
  `return JSON.stringify({...})`.
- Mã chạy theo thứ tự: các hàm app ghép sẵn → nội dung `lib.js` → script. Hằng/hàm khai báo trong
  `lib.js` dùng được ở mọi script. Không khai báo lại cùng tên trong script (lỗi `const` trùng).
- Các hàm có sẵn:
  - `abs(href)`: chuyển href thành URL tuyệt đối; trả `null` nếu rỗng, `#…` hoặc `javascript:`.
  - `txt(el)`: chữ của phần tử, đã gộp khoảng trắng; trả `''` nếu `el` là null.
  - `sleep(ms)`.
  - `waitFor(fn, ms)`: gọi `fn` mỗi 200ms cho tới khi trả giá trị truthy hoặc hết `ms`; trả giá trị đó
    hoặc `null`.
  - `meta(name)`: nội dung của `<meta property|name="…">`, hoặc `''`.
- Tham số được truyền như biến có sẵn: `query` (ở `search`, `searchSubmit`); `start`, `size` (ở `tocPage`).
  Ba tên này có mặt ở **mọi** script: không khai báo `const`/`let` trùng tên (lỗi "already been declared").
- **Cấm:** `import`/`require`, tải thư viện ngoài, `eval` mã tải về, gửi dữ liệu hay cookie tới tên miền
  khác, tự chuyển trang bằng `location = …` (chỉ `searchSubmit` được gửi form). Được dùng `fetch` tới
  **cùng tên miền** khi trang tự gọi API JSON.
- Không để script ném lỗi khi thiếu một phần tử: dùng `?.` và giá trị mặc định. Thiếu dữ liệu phụ thì để
  `''`/`null`, không được làm hỏng cả kết quả.
- Mọi URL trả về phải **tuyệt đối**: luôn bọc bằng `abs(...)`.

## 5. Kết quả của từng script

Trường nào không có thì trả `''` (chữ) hoặc `null` (URL). Đừng bỏ trống các trường bắt buộc.

### `bookList`: chạy ở trang danh sách, thể loại hoặc kết quả tìm kiếm

```js
{ sections: [{ title: '', viewAllUrl: null, books: [
    { url, title, author, coverUrl, status, tag, views }   // url, title bắt buộc
  ] }],
  nextPageUrl,        // trang sau của danh sách, hoặc null
  loginRequired }     // true nếu trang báo cần đăng nhập (chỉ có tác dụng khi danh sách rỗng)
```

- Trang có nhiều khối ("Hot", "Mới cập nhật") thì mỗi khối là một `section`, kèm `viewAllUrl` nếu có
  link "Xem thêm". Trang chỉ có một danh sách thì dùng một section với `title: ''`.
- Lọc trùng theo `url`; bỏ link không phải trang truyện, như link chương hay link "Đọc ngay" (lọc theo
  mẫu URL ở mục 2).

### `bookDetail`: chạy ở trang truyện

```js
{ url: location.href, title, coverUrl, author, status, hanViet, updatedAt, latest, description,
  firstChapterUrl,              // null được: app lấy chương đầu của mục lục
  index: { chapters: [{ title, url, volume }], pages: [] },
  tocUrl,                       // URL trang mục lục riêng nếu có (cần script `toc`), không thì null
  loginRequired }
```

- `description`: giữ xuống dòng giữa các đoạn (dùng `innerText`, không dùng `txt`).
- Mục lục nằm ngay trong trang thì đưa vào `index.chapters`. Nếu nằm ở trang khác thì trả `tocUrl` và
  viết `toc.js`. Nếu trang chia mục lục theo khoảng ("1–50", "51–100"…) thì trả
  `pages: [{ start, size, active }]` và viết `tocPage.js` (xem `wikicv`).
- `chapters` phải xếp **từ cũ đến mới** (chương 1 đầu tiên) và không trùng `url`.

### `toc`: chạy ở `tocUrl` và từng trang tiếp theo

```js
{ chapters: [{ title, url, volume }], nextPageUrl }   // app tự đi theo nextPageUrl, tối đa limits.tocPages trang
```

Bỏ khối "chương mới nhất" ở đầu trang (bị trùng với danh sách chính). Nếu trang xếp mới→cũ thì đảo lại.

### `chapter`: chạy ở trang chương

```js
{ title, bookTitle, paragraphs: ['đoạn 1', 'đoạn 2'], nextUrl, prevUrl, bookUrl, loginRequired,
  // Chỉ khi một chương bị chia nhiều trang:
  nextPageUrl, nextPageSameChapter, chapterKey, chapterUrl }
```

- `paragraphs`: mỗi phần tử là một đoạn chữ thuần, đã `trim`, không rỗng, không chứa HTML. Không đưa vào:
  tiêu đề chương, tên trang web, quảng cáo, "Bạn đang đọc truyện tại…", "Chương trước/sau". Lọc bằng một
  regex quảng cáo đặt trong `lib.js`.
- Nội dung ngăn bằng `<br>` thì tách theo `innerText.split(/\n+/)`; nội dung dùng `<p>` thì lấy `txt`
  của từng `<p>`.
- `nextUrl`/`prevUrl` là `null` ở chương cuối/đầu. Đừng trả link `javascript:` hoặc link về trang
  mục lục.
- Chương bị chia trang: trả `nextPageUrl`. Nếu chắc trang sau cùng chương thì đặt
  `nextPageSameChapter: true`. Nếu không chắc thì trả `chapterKey` (ví dụ tiêu đề đã bỏ "(1/3)") và
  `chapterUrl` (URL đầu chương): app so khoá để biết trang sau đã sang chương mới chưa.
- Trang báo cần đăng nhập hoặc mua chương thì trả `paragraphs: []` và `loginRequired: true`.
- Truyện audio: xem [README.md#truyện-audio](README.md#truyện-audio).
- **Truyện tranh:** trả `paragraphs: []` và `images: ['url ảnh trang 1', 'url ảnh trang 2', …]` (URL tuyệt
  đối, đúng thứ tự đọc, bỏ ảnh quảng cáo / placeholder). Chương chia nhiều trang thì app nối `images`
  của các trang như với `paragraphs`. App tự gửi `Referer` là URL chương khi tải ảnh. Bật Dịch thì app
  đọc chữ trên ảnh và đè bản dịch lên, plugin không phải làm gì thêm; `language` của plugin là ngôn
  ngữ chữ trên ảnh. Xem [twmanga/](twmanga/).

### `search` + `searchSubmit`: chỉ khi trang tìm kiếm bằng form POST

`search` chạy ở `baseUrl/`: điền `query` vào ô tìm kiếm rồi trả `{ ok: true, url }`. Form GET thì
trả URL kết quả; form POST thì trả `url: null`, khi đó app chạy `searchSubmit` để gửi form. Kết quả
được đọc bằng `bookList`. Xem `novel543/search.js` và `novel543/search_submit.js`.

## 6. Viết sao cho bền

- **Thứ tự ưu tiên khi chọn selector:** thẻ `meta` (`og:title`, `og:image`, `og:novel:author`,
  `og:novel:status`, `og:description`) → `id` → class mang nghĩa (`.chapter-content`) → dò theo dấu
  hiệu (mẫu URL, chữ trên nút như "Chương sau", "下一章", khối chữ dài nhất). Không dùng selector kiểu
  `div > div:nth-child(3)`.
- Mỗi thông tin quan trọng có **một cách dự phòng**, ví dụ `meta('og:title') || txt(h1) || document.title`.
- Luôn `await waitFor(() => <phần tử chính>, 6000–10000)` ở đầu script. Đừng `sleep` cứng.
- Ảnh lười tải (lazy load): đọc `data-src`/`data-original` trước, rồi mới tới `src`. Bỏ ảnh placeholder
  (`data:image`, `loading.gif`).
- Trang có hai bản `www.`/`m.`: so tên miền sau khi bỏ tiền tố (xem `sameHost` trong `novel543/lib.js`),
  và khai báo `hosts`.
- Đặt hàm dùng chung (mẫu URL, `linkByText`, regex quảng cáo) trong `lib.js`.
- Comment trong code viết **tiếng Việt**, giải thích *tại sao* chọn cách đó.

## 7. Khung mẫu

`lib.js`:

```js
// Mẫu URL của trang (xem khảo sát): truyện /truyen/<slug>/, chương /truyen/<slug>/chuong-<n>.
const BOOK_RE = /^\/truyen\/[^/]+\/?$/;
const CHAPTER_RE = /^\/truyen\/[^/]+\/chuong-/;
const AD_RE = /truyện được đăng tại|bạn đang đọc|nguồn:/i;
const linkByText = (re) => {
  for (const a of document.querySelectorAll('a[href]')) {
    const u = abs(a.getAttribute('href'));
    if (u && re.test(txt(a)) && u !== location.href) return u;
  }
  return null;
};
const imgSrc = (img) => img ? abs(img.getAttribute('data-src') || img.getAttribute('data-original') || img.getAttribute('src')) : null;
```

`book_list.js`:

```js
await waitFor(() => document.querySelector('a[href*="/truyen/"]'), 8000);
const books = new Map();
for (const a of document.querySelectorAll('a[href]')) {
  const url = abs(a.getAttribute('href'));
  if (!url || !BOOK_RE.test(new URL(url).pathname)) continue;
  const card = a.closest('li, article, [class*=item]') || a.parentElement;
  const b = books.get(url) || { url, title: '', author: '', coverUrl: null, status: '', tag: '', views: '' };
  b.title ||= (a.getAttribute('title') || txt(a)).trim();
  b.coverUrl ||= imgSrc(card?.querySelector('img'));
  b.author ||= txt(card?.querySelector('[class*=author]'));
  books.set(url, b);
}
const list = [...books.values()].filter((b) => b.title);
return JSON.stringify({
  sections: list.length ? [{ title: '', viewAllUrl: null, books: list }] : [],
  nextPageUrl: linkByText(/^(Trang sau|Sau|»|›|Next)$/i),
});
```

`chapter.js`:

```js
const box = await waitFor(() => document.querySelector('#chapter-content, .chapter-content'), 8000);
const raw = box ? box.innerText.split(/\n+/) : [];
const title = txt(document.querySelector('h1, .chapter-title'));
return JSON.stringify({
  title,
  bookTitle: txt(document.querySelector('.breadcrumb a:nth-last-child(2)')),
  paragraphs: raw.map((s) => s.trim()).filter((s) => s && s !== title && !AD_RE.test(s)),
  nextUrl: linkByText(/^(Chương sau|Chương tiếp)/i),
  prevUrl: linkByText(/^(Chương trước)/i),
  bookUrl: abs(document.querySelector('.breadcrumb a:nth-last-child(2)')?.getAttribute('href')),
  loginRequired: !box && /đăng nhập/i.test(document.body.innerText),
});
```

## 8. Kiểm tra trước khi giao

- [ ] `flutter test test/plugins_bundle_test.dart` qua (nếu máy không có Node.js thì phần kiểm tra cú pháp
      bị bỏ qua: tự đọc lại code thật kỹ).
- [ ] Mọi script đều `return`, mọi URL trả về đều tuyệt đối.
- [ ] `chapters` xếp cũ→mới, không trùng; `paragraphs` không chứa quảng cáo hay tiêu đề.
- [ ] Không gửi dữ liệu ra tên miền khác, không dùng thư viện ngoài.
- [ ] `version` khớp giữa `plugin.json` và `index.json` (và đã tăng nếu sửa plugin cũ).
- [ ] Nếu được, thử trong app: nút **Nguồn truyện** ở màn chính → **⋮ → Cài từ URL plugin.json** (chạy
      `npx http-server plugins` trong mạng LAN). Thử đủ: mở tab Khám phá → vào một truyện → mở chương 1 →
      bấm chương sau → tìm kiếm.
