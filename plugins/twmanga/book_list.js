await waitFor(() => document.querySelector('.comics-card, a[href^="/comic/"]'), 8000);

const books = new Map();
for (const card of document.querySelectorAll('.comics-card')) {
  const a = card.querySelector('a[href]');
  const u = a && urlOf(a);
  if (!u || !isBookPath(u.pathname)) continue;
  const key = location.origin + u.pathname.replace(/\/$/, '');
  if (books.has(key)) continue;
  const img = card.querySelector('amp-img, img');
  const tags = Array.from(card.querySelectorAll('.tabs .tab')).map(txt).filter(Boolean);
  books.set(key, {
    url: key,
    title: a.getAttribute('title') || txt(card.querySelector('h3')) || '',
    author: '',
    coverUrl: img ? imgSrc(img) : null,
    status: txt(card.querySelector('small')).replace(/^更新至\s*/, ''),
    tag: tags.join(', '),
    views: '',
  });
}
// Trang tìm kiếm / thể loại có thể không dùng .comics-card: lấy mọi link truyện.
if (!books.size) {
  for (const a of document.querySelectorAll('a[href^="/comic/"]')) {
    const u = urlOf(a);
    if (!u || !isBookPath(u.pathname)) continue;
    const key = location.origin + u.pathname.replace(/\/$/, '');
    const t = a.getAttribute('title') || txt(a);
    if (!t || books.has(key)) continue;
    const img = a.querySelector('amp-img, img');
    books.set(key, { url: key, title: t, author: '', coverUrl: img ? imgSrc(img) : null, status: '', tag: '', views: '' });
  }
}

let nextPageUrl = null;
const page = Number(new URL(location.href).searchParams.get('page') || '1');
for (const a of document.querySelectorAll('a[href*="page="]')) {
  const u = urlOf(a);
  if (u && /^\/classify/.test(u.pathname) && Number(u.searchParams.get('page')) === page + 1) { nextPageUrl = u.href; break; }
}
return JSON.stringify({
  sections: books.size ? [{ title: '', viewAllUrl: null, books: Array.from(books.values()) }] : [],
  nextPageUrl,
});
