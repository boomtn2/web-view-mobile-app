await waitFor(() => document.querySelector('.comic-contain__item, amp-img[id^="chapter-img"]'), 10000);

// Ảnh trang: <amp-img class="comic-contain__item" data-src="…">. Bỏ trùng (AMP có thể
// lồng thêm <img> bên trong).
const images = [];
for (const el of document.querySelectorAll('amp-img.comic-contain__item, amp-img[id^="chapter-img"], .comic-contain img')) {
  const s = imgSrc(el);
  if (s && !images.includes(s)) images.push(s);
}

// Tiêu đề dạng "197 Tên chương(1/4) - Tên truyện - 包子漫畫".
const parts = document.title.split(' - ');
const rawTitle = (txt(document.querySelector('.comic-chapter .header h1, h1.title')) || parts[0] || '').trim();
const title = rawTitle.replace(/\s*[（(]\s*\d+\s*\/\s*\d+\s*[)）]\s*$/, '').trim();
const bookTitle = parts.length >= 3 ? parts[parts.length - 2].trim() : '';

const startUrl = chapterStart(here(location.href));
const linkOf = (sel) => { const a = document.querySelector(sel); return a ? here(abs(a.getAttribute('href'))) : null; };
const next = linkOf('#next-chapter');
const prev = linkOf('#prev-chapter');
// "Chương sau" của trang 1/4 thực ra là trang 2/4 của cùng chương.
const samePage = next && chapterStart(next) === startUrl;
const id = comicIdOf(location.pathname);

return JSON.stringify({
  url: location.href,
  chapterUrl: startUrl,
  chapterKey: title.replace(/\s+/g, ''),
  title,
  bookTitle,
  paragraphs: [],
  images,
  nextUrl: samePage ? null : next,
  nextPageUrl: samePage ? next : null,
  nextPageSameChapter: !!samePage,
  prevUrl: prev && chapterStart(prev) !== startUrl ? chapterStart(prev) : null,
  bookUrl: id ? location.origin + '/comic/' + id : null,
});
