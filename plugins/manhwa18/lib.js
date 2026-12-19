// Manhwa18CC dùng link truyện /webtoon/<slug> và link chương
// /webtoon/<slug>/chapter-<số>. Nội dung chương là dãy ảnh trong .read-content.
const isBookPath = (path) => /^\/webtoon\/[^/]+\/?$/.test(path);
const isChapterPath = (path) => /^\/webtoon\/[^/]+\/chapter-[^/]+\/?$/.test(path);
const urlOf = (el) => {
  if (!el) return null;
  const href = el.getAttribute('href');
  return href ? abs(href) : null;
};
const imageUrl = (el) => {
  if (!el) return null;
  const src = el.getAttribute('data-src') || el.getAttribute('data-original') || el.getAttribute('src') || '';
  if (!src || src.startsWith('data:') || /(?:loading|placeholder|default)/i.test(src)) return null;
  return abs(src);
};
const cleanTitle = (value) => (value || '').replace(/^\s*18\+\s*/i, '').trim();
const chapterNumber = (url) => {
  const m = (url || '').match(/\/chapter-(\d+(?:-\d+)?)\/?$/i);
  if (!m) return null;
  return Number(m[1].replace(/-(\d+)$/, '.$1'));
};
