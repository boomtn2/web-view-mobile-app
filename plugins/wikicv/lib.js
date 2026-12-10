// Hàm dùng chung cho các script của wikicv.org (ghép sau jsCommon của app).
const needsLogin = () => !!document.body && document.body.innerText.includes('Đăng nhập để xem nội dung');
const isLoggedIn = () => !document.querySelector('nav [data-action="login"]');
const bookPathRe = /^\/truyen\/[^\/?#]+\/?$/;
const chapterPathRe = /\/truyen\/[^\/?#]+\/[^\/?#]+/;

const parseBook = (it) => {
  const a = it.querySelector('.info-col a[href*="/truyen/"]') || it.querySelector('a[href*="/truyen/"]');
  if (!a) return null;
  const img = it.querySelector('img');
  const st = it.querySelector('a[href*="status="]');
  const stats = Array.from(it.querySelectorAll('.book-stats span[data-ready]')).map(txt);
  return {
    url: abs(a.getAttribute('href')),
    title: txt(it.querySelector('.book-title')) || a.getAttribute('data-tooltip') || txt(a),
    author: txt(it.querySelector('.book-author')),
    coverUrl: img ? abs(img.getAttribute('src')) : null,
    status: txt(st),
    tag: txt(it.querySelector('.book-gender')),
    views: stats[0] || '',
  };
};

const parseIndex = () => {
  const vl = document.querySelector('.volume-list');
  if (!vl) return { chapters: [], pages: [] };
  const chapters = [];
  const seen = new Set();
  let volume = '';
  for (const el of vl.querySelectorAll('*')) {
    if (el.tagName === 'A') {
      const h = el.getAttribute('href') || '';
      if (chapterPathRe.test(h)) {
        const u = abs(h);
        if (u && !seen.has(u)) { seen.add(u); chapters.push({ title: txt(el), url: u, volume }); }
      }
    } else if (el.matches('h1,h2,h3,h4,h5,h6,.volume-title,.volume-name') && !el.querySelector('a[href*="/truyen/"]')) {
      const t = txt(el);
      if (t) volume = t;
    }
  }
  const pages = Array.from(vl.querySelectorAll('[data-action="loadBookIndex"]'))
    .map(el => ({
      start: parseInt(el.getAttribute('data-start'), 10),
      size: parseInt(el.getAttribute('data-size'), 10),
      active: !!el.closest('.active'),
    }))
    .filter(p => !isNaN(p.start) && !isNaN(p.size));
  return { chapters, pages };
};
