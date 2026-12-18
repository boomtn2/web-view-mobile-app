await waitFor(() => document.querySelector('.comics-detail__title, h1') && document.querySelector('.comics-chapters__item'), 8000);
const id = comicIdOf(location.pathname);

// Danh sách đủ nằm ở #chapter-items và #chapters_other_list (cũ → mới); khối "最新章節"
// ở trên chỉ lặp lại vài chương mới nhất nên bỏ qua. Link là /user/page_direct?…: đổi
// thẳng ra URL trang chương để không phải qua chuyển hướng.
let items = Array.from(document.querySelectorAll('#chapter-items a.comics-chapters__item, #chapters_other_list a.comics-chapters__item'));
if (!items.length) items = Array.from(document.querySelectorAll('a.comics-chapters__item'));
const chapters = [];
const seen = new Set();
for (const a of items) {
  const u = urlOf(a);
  if (!u) continue;
  let url = null;
  if (u.pathname.includes('page_direct')) {
    const section = u.searchParams.get('section_slot');
    const slot = u.searchParams.get('chapter_slot');
    if (section !== null && slot !== null) url = chapterUrl(u.searchParams.get('comic_id') || id, section, slot);
  } else if (/^\/comic\/chapter\//.test(u.pathname)) {
    url = here(u.href);
  }
  if (!url || seen.has(url)) continue;
  seen.add(url);
  chapters.push({ title: txt(a), url, volume: '' });
}
const slotOf = (c) => (c.url.match(/(\d+)_(\d+)\.html$/) || []).slice(1).map(Number);
if (chapters.length > 1) {
  const [a0, a1] = slotOf(chapters[0]);
  const [b0, b1] = slotOf(chapters[chapters.length - 1]);
  if (a0 > b0 || (a0 === b0 && a1 > b1)) chapters.reverse();
}

const tags = Array.from(document.querySelectorAll('.tag-list span')).map(txt).filter(Boolean);
return JSON.stringify({
  url: location.href,
  title: meta('og:novel:book_name') || txt(document.querySelector('.comics-detail__title')) || document.title,
  coverUrl: abs(meta('og:image')),
  author: meta('og:novel:author') || txt(document.querySelector('.comics-detail__author')),
  status: tags.length ? tags[0] : '',
  hanViet: '',
  updatedAt: '',
  latest: '',
  description: (document.querySelector('.comics-detail__desc')?.innerText || meta('og:description') || '').trim(),
  firstChapterUrl: chapters.length ? chapters[0].url : null,
  tocUrl: null,
  index: { chapters, pages: [] },
});
