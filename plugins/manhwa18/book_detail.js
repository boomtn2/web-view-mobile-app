await waitFor(() => document.querySelector('#chapterlist a.chapter-name, .post-title h1, h1'), 8000);

const cover = document.querySelector('.summary_image img, img[alt]');
const author = Array.from(document.querySelectorAll('.author-content a')).map(txt).filter(Boolean).join(', ');
let status = '';
let updatedAt = '';
for (const item of document.querySelectorAll('.post-status .post-content_item')) {
  const label = txt(item.querySelector('.summary-heading')).toLowerCase();
  const value = txt(item.querySelector('.summary-content'));
  if (/status/.test(label)) status = value;
  if (/release/.test(label)) updatedAt = value;
}

const chapters = [];
const seen = new Set();
for (const a of document.querySelectorAll('#chapterlist a.chapter-name, #chapterlist a[href]')) {
  const url = urlOf(a);
  if (!url || !isChapterPath(new URL(url).pathname) || seen.has(url)) continue;
  seen.add(url);
  chapters.push({ title: txt(a) || a.getAttribute('title') || '', url, volume: '' });
}
// Trang nguồn xếp chương mới nhất trước; app cần mục lục từ chương cũ đến mới.
chapters.sort((a, b) => {
  const an = chapterNumber(a.url);
  const bn = chapterNumber(b.url);
  if (an === null || bn === null || an === bn) return 0;
  return an - bn;
});

const title = cleanTitle(txt(document.querySelector('.post-title h1, h1')) || meta('og:title') || document.title);
const description = (document.querySelector('.panel-story-description .dsct')?.innerText || meta('og:description') || '').trim();
return JSON.stringify({
  url: location.href,
  title,
  coverUrl: abs(meta('og:image')) || imageUrl(cover),
  author,
  status,
  hanViet: '',
  updatedAt,
  latest: chapters.length ? chapters[chapters.length - 1].title : '',
  description,
  firstChapterUrl: chapters.length ? chapters[0].url : null,
  tocUrl: null,
  index: { chapters, pages: [] },
});
