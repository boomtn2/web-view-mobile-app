await waitFor(() => document.querySelector('.manga-item a[href^="/webtoon/"], a[href^="/webtoon/"]'), 8000);

const books = new Map();
for (const card of document.querySelectorAll('.manga-item')) {
  const a = Array.from(card.querySelectorAll('a[href]')).find((link) => {
    const url = urlOf(link);
    return url && isBookPath(new URL(url).pathname);
  });
  const url = urlOf(a);
  if (!url || !isBookPath(new URL(url).pathname)) continue;
  const title = cleanTitle(a.getAttribute('title') || txt(a));
  if (!title) continue;
  const cover = imageUrl(card.querySelector('.thumb img, img'));
  const tag = txt(card.querySelector('.badge-adult'));
  const latest = txt(card.querySelector('.list-chapter .chapter a'));
  books.set(url, {
    url,
    title,
    author: '',
    coverUrl: cover,
    status: latest,
    tag,
    views: '',
  });
}

// Kết quả tìm kiếm đôi khi đổi layout; vẫn dò link truyện nếu không có .manga-item.
if (!books.size) {
  for (const a of document.querySelectorAll('a[href]')) {
    const url = urlOf(a);
    if (!url || !isBookPath(new URL(url).pathname)) continue;
    const title = cleanTitle(a.getAttribute('title') || txt(a) || a.querySelector('img')?.getAttribute('alt'));
    if (!title || books.has(url)) continue;
    books.set(url, {
      url,
      title,
      author: '',
      coverUrl: imageUrl(a.querySelector('img')),
      status: '',
      tag: '',
      views: '',
    });
  }
}

let nextPageUrl = null;
const pageMatch = location.pathname.match(/^\/raw(?:\/(\d+))?\/?$/);
const currentPage = pageMatch ? Number(pageMatch[1] || 1) : 0;
if (currentPage > 0) {
  for (const a of document.querySelectorAll('.pagination a[href], a[href]')) {
    const url = urlOf(a);
    if (!url) continue;
    const m = new URL(url).pathname.match(/^\/raw\/(\d+)\/?$/);
    if (m && Number(m[1]) === currentPage + 1) {
      nextPageUrl = url;
      break;
    }
  }
}

const list = Array.from(books.values());
return JSON.stringify({
  sections: list.length ? [{ title: '', viewAllUrl: null, books: list }] : [],
  nextPageUrl,
});
