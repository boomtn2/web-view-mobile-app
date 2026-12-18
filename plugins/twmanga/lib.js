// Baozi Manhua: trang dựng sẵn ở server (Nuxt + AMP), ảnh dùng thẻ <amp-img>.
// - Link truyện: /comic/<id>; link chương: /comic/chapter/<id>/<phần>_<số>.html,
//   chương dài chia trang thêm _2, _3… (vd. 0_200_2.html).
// - Trang chương trỏ sang tên miền phụ (twbzmg.com): đổi về tên miền đang mở để
//   cookie và lịch sử đọc thống nhất.
const comicIdOf = (path) => { const m = path.match(/^\/comic\/(?:chapter\/)?([^/?#]+)/); return m && m[1] !== 'chapter' && m[1] !== 'sitemap' ? m[1] : ''; };
const isBookPath = (path) => /^\/comic\/[^/]+\/?$/.test(path) && !/^\/comic\/(chapter|sitemap)\b/.test(path);
const urlOf = (a) => { try { return new URL(a.getAttribute('href'), location.href); } catch (e) { return null; } };
const here = (u) => { if (!u) return null; try { const x = new URL(u, location.href); return location.origin + x.pathname; } catch (e) { return null; } };
const chapterUrl = (id, section, slot) => location.origin + '/comic/chapter/' + id + '/' + section + '_' + slot + '.html';
// Trang con của cùng chương: 0_200.html → 0_200_2.html, 0_200_3.html…
const chapterStart = (u) => (u ? u.replace(/^(.*\/\d+_\d+)_\d+\.html$/, '$1.html') : u);
const imgSrc = (el) => {
  const s = el.getAttribute('data-src') || el.getAttribute('src') || '';
  return s && !s.startsWith('data:') && !/default_cover|loading/.test(s) ? abs(s) : null;
};
