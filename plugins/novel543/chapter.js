await waitFor(() => document.body && document.body.innerText.length > 300, 8000);

// Khối nội dung: ưu tiên phần tử có nhiều chữ nhất nằm trong các <p> con trực tiếp.
let best = null, bestLen = 0;
for (const el of document.querySelectorAll('div, article, section')) {
  let len = 0;
  for (const c of el.children) if (c.tagName === 'P') len += c.textContent.length;
  if (len > bestLen) { best = el; bestLen = len; }
}
if (bestLen < 200) {
  best = null; bestLen = 0;
  for (const el of document.querySelectorAll('#content, .content, [class*=content], [id*=content], #chaptercontent, #txt, .txt, article')) {
    let linkLen = 0;
    for (const a of el.querySelectorAll('a')) linkLen += a.textContent.length;
    const len = (el.innerText || '').length - linkLen * 2;
    if (len > bestLen) { best = el; bestLen = len; }
  }
}

const AD = /novel543|溫馨提示|温馨提示|加入書架|加入书架|本章未完|點擊下一頁|点击下一页|請收藏|请收藏|加入書籤|加入书签|章節錯誤|章节错误|手機閱讀|手机阅读|最新網址|最新网址/i;
const rawTitle = txt(document.querySelector('h1')) || document.title;
let paragraphs = [];
if (best) {
  const ps = Array.from(best.querySelectorAll('p')).map(txt).filter(Boolean);
  paragraphs = ps.length >= 3 ? ps : best.innerText.split(/\n+/).map(s => s.trim()).filter(Boolean);
}
paragraphs = paragraphs.filter(p => !AD.test(p) && p !== rawTitle);

// novel543 chia một chương thành nhiều trang (8096_1.html, 8096_1_2.html…) và vẫn
// ghi link là "下一章". Nhận trang con của cùng chương theo URL.
const PAGED = /^(.*\/\d+_\d+)_\d+\.html$/;
const chapterStart = (u) => { if (!u) return null; const m = u.match(PAGED); return m ? m[1] + '.html' : u; };
const isPageOf = (u, chapterUrl) => {
  const base = chapterStart(chapterUrl);
  if (!base.endsWith('.html')) return false;
  const stem = base.slice(0, -5);
  return u.startsWith(stem) && /^_\d+\.html$/.test(u.slice(stem.length));
};
const PAGE_MARKER = /\s*([（(]\s*\d+\s*\/\s*\d+\s*[)）]|第\s*\d+\s*[頁页])\s*/g;
const title = rawTitle.replace(PAGE_MARKER, ' ').trim();

const here = chapterStart(location.href);
const nextPage = linkByText(/^(下一頁|下一页|下頁|下页)$/);
const nextChap = linkByText(/^(下一章|下章)$/);
const prev = chapterStart(linkByText(/^(上一章|上章)$/));
let nextPageUrl = nextPage, nextPageSameChapter = false, nextUrl = null;
if (!nextPage && nextChap) {
  if (isPageOf(nextChap, here)) { nextPageUrl = nextChap; nextPageSameChapter = true; }
  else nextUrl = chapterStart(nextChap);
}

const bookId = bookIdOf(location.pathname);
return JSON.stringify({
  url: location.href,
  chapterUrl: here,
  chapterKey: title.replace(/\s+/g, ''),
  title,
  bookTitle: meta('og:novel:book_name') || '',
  paragraphs,
  nextUrl,
  nextPageUrl,
  nextPageSameChapter,
  prevUrl: prev && prev !== here ? prev : null,
  bookUrl: bookId ? location.origin + '/' + bookId + '/' : null,
});
