// Danh sách chương ở trang mục lục. Bỏ các khối trùng như "chương mới nhất" ở đầu
// trang, và đảo thứ tự nếu trang xếp mới nhất lên trước.
const bookId = bookIdOf(location.pathname);
const re = chapterRe(bookId);
const isChapter = (a) => { const u = urlOf(a); return u && sameHost(u) && re.test(u.pathname); };
await waitFor(() => Array.from(document.querySelectorAll('a[href]')).filter(isChapter).length > 0, 8000);

const groups = new Map();
for (const a of document.querySelectorAll('a[href]')) {
  if (!isChapter(a)) continue;
  const box = a.closest('ul, ol, dl, tbody, div') || document.body;
  if (!groups.has(box)) groups.set(box, []);
  groups.get(box).push({ title: txt(a), url: urlOf(a).href, volume: '' });
}
const all = Array.from(groups.values());
const count = new Map();
for (const list of all) for (const c of list) count.set(c.url, (count.get(c.url) || 0) + 1);
const biggest = Math.max(0, ...all.map(l => l.length));
const kept = all.filter(l => l.length === biggest || !l.every(c => count.get(c.url) > 1));

const seen = new Set();
const chapters = [];
for (const list of kept) for (const c of list) {
  if (seen.has(c.url)) continue;
  seen.add(c.url);
  chapters.push(c);
}
const key = (c) => (new URL(c.url).pathname.match(/\d+/g) || []).slice(1).map(Number);
const cmp = (a, b) => { for (let i = 0; i < Math.max(a.length, b.length); i++) { const d = (a[i] || 0) - (b[i] || 0); if (d) return d; } return 0; };
if (chapters.length > 1 && cmp(key(chapters[0]), key(chapters[chapters.length - 1])) > 0) chapters.reverse();

return JSON.stringify({ chapters, nextPageUrl: linkByText(NEXT_PAGE, (u) => re.test(new URL(u).pathname)) });
