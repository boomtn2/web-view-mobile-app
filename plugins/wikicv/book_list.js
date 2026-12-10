await waitFor(() => document.querySelector('.book-item') || needsLogin(), 5000);

const sections = [];
const used = new Set();
for (const bl of document.querySelectorAll('.book-list')) {
  let title = '', viewAllUrl = null;
  let s = bl.previousElementSibling;
  while (s && !s.classList.contains('book-list')) {
    if (!viewAllUrl && s.classList.contains('view-all')) {
      const a = s.querySelector('a[href]');
      if (a) viewAllUrl = abs(a.getAttribute('href'));
    }
    if (s.classList.contains('category')) { title = txt(s); break; }
    s = s.previousElementSibling;
  }
  const books = Array.from(bl.querySelectorAll('.book-item'))
    .map(it => { used.add(it); return parseBook(it); })
    .filter(b => b && b.url);
  if (books.length) sections.push({ title, viewAllUrl, books });
}
const rest = Array.from(document.querySelectorAll('.book-item'))
  .filter(it => !used.has(it)).map(parseBook).filter(b => b && b.url);
if (rest.length) sections.push({ title: '', viewAllUrl: null, books: rest });

// Dự phòng: trang không dùng thẻ .book-item thì lấy mọi liên kết tới truyện.
if (!sections.length) {
  const seen = new Set();
  const books = [];
  for (const a of document.querySelectorAll('main a[href*="/truyen/"]')) {
    const u = abs(a.getAttribute('href'));
    if (!u || !bookPathRe.test(new URL(u).pathname) || seen.has(u)) continue;
    const title = a.getAttribute('data-tooltip') || txt(a);
    if (!title) continue;
    seen.add(u);
    books.push({ url: u, title, author: '', coverUrl: null, status: '', tag: '', views: '' });
  }
  if (books.length) sections.push({ title: '', viewAllUrl: null, books });
}

let nextPageUrl = null;
const active = document.querySelector('.pagination li.active');
const next = active && active.nextElementSibling;
if (next && !next.classList.contains('disabled')) {
  const a = next.querySelector('a[href]');
  if (a) nextPageUrl = abs(a.getAttribute('href'));
}

return JSON.stringify({ sections, nextPageUrl, loginRequired: needsLogin(), loggedIn: isLoggedIn() });
