await waitFor(() => Array.from(document.querySelectorAll('a[href]')).some(a => { const u = urlOf(a); return u && isBookPath(u.pathname); }), 6000);

const SKIP = /^(詳情|详情|閱讀|阅读|開始閱讀|开始阅读|立即閱讀|立即阅读|加入書架|加入书架|目錄|目录|更多)$/;
const books = new Map();
for (const a of document.querySelectorAll('a[href]')) {
  const u = urlOf(a);
  if (!u || !sameHost(u) || !isBookPath(u.pathname)) continue;
  const key = u.origin + u.pathname.replace(/\/?$/, '/');
  const card = a.closest('li, dl, tr, [class*=item], [class*=book], [class*=card]') || a.parentElement;
  const img = a.querySelector('img') || (card && card.querySelector('img'));
  let b = books.get(key);
  if (!b) {
    b = { url: key, title: '', author: '', coverUrl: null, status: '', tag: '', views: '' };
    books.set(key, b);
  }
  const t = (a.getAttribute('title') || txt(a) || (img && img.getAttribute('alt')) || '').trim();
  if (!b.title && t && t.length <= 60 && !SKIP.test(t)) b.title = t;
  if (!b.coverUrl && img) {
    b.coverUrl = abs(img.getAttribute('data-src') || img.getAttribute('data-original') || img.getAttribute('src'));
  }
  if (card && !b.author) {
    const au = card.querySelector('[class*=author]');
    if (au) b.author = txt(au).replace(/^作者[:：]\s*/, '');
  }
  if (card && !b.tag) {
    const tg = card.querySelector('[class*=cate], [class*=sort], [class*=type], [class*=tag]');
    if (tg) b.tag = txt(tg);
  }
}
const list = Array.from(books.values()).filter(b => b.title);
return JSON.stringify({
  sections: list.length ? [{ title: '', viewAllUrl: null, books: list }] : [],
  nextPageUrl: linkByText(NEXT_PAGE),
});
