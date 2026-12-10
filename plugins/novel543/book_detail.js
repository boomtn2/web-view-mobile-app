await waitFor(() => document.querySelector('h1') || meta('og:title'), 6000);
const bookId = bookIdOf(location.pathname);
const byLabel = (re) => {
  for (const el of document.querySelectorAll('p, span, div, dd, li, td')) {
    const t = txt(el);
    if (t.length < 40 && re.test(t) && el.children.length <= 2) return t.replace(re, '').trim();
  }
  return '';
};
const coverImg = document.querySelector('[class*=cover] img, [class*=pic] img, [class*=img] img');
const descEl = document.querySelector('[class*=intro], [class*=desc], [class*=summary], #intro');
const ogDesc = meta('og:description');
const descText = descEl ? descEl.innerText.trim() : '';

const re = chapterRe(bookId);
const chapters = [];
const seen = new Set();
for (const a of document.querySelectorAll('a[href]')) {
  const u = urlOf(a);
  if (!u || !sameHost(u) || !re.test(u.pathname) || seen.has(u.href)) continue;
  seen.add(u.href);
  chapters.push({ title: txt(a), url: u.href, volume: '' });
}
let tocUrl = null;
for (const a of document.querySelectorAll('a[href]')) {
  const u = urlOf(a);
  if (!u || !sameHost(u)) continue;
  if (/\/dir\/?$/.test(u.pathname) || /^(目錄|目录|全部章節|全部章节|章節目錄|章节目录|查看目錄|完整目錄)$/.test(txt(a))) {
    if (u.href !== location.href) { tocUrl = u.href; break; }
  }
}
const firstRead = linkByText(/^(開始閱讀|开始阅读|立即閱讀|立即阅读|從頭閱讀|从头阅读|閱讀|阅读)$/, (u) => !re.test(new URL(u).pathname));

return JSON.stringify({
  url: location.href,
  title: meta('og:novel:book_name') || txt(document.querySelector('h1')) || meta('og:title') || document.title,
  coverUrl: abs(meta('og:image')) || (coverImg ? abs(coverImg.getAttribute('data-src') || coverImg.getAttribute('src')) : null),
  author: meta('og:novel:author') || byLabel(/^作\s*者[:：]?\s*/),
  status: meta('og:novel:status') || byLabel(/^(狀態|状态)[:：]?\s*/),
  hanViet: '',
  updatedAt: meta('og:novel:update_time') || byLabel(/^(更新|更新時間|更新时间)[:：]\s*/),
  latest: meta('og:novel:latest_chapter_name'),
  description: descText.length >= ogDesc.length ? descText : ogDesc,
  firstChapterUrl: firstRead,
  tocUrl,
  index: { chapters, pages: [] },
});
