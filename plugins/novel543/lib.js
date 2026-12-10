// Không phụ thuộc tên class cụ thể mà dò theo dấu hiệu chung của trang truyện chữ Trung:
// - link truyện dạng /<id số>/, link chương /<id số>/<tên>.html;
// - thẻ meta og:novel:* cho tên truyện, tác giả, tình trạng...;
// - chữ "目錄", "下一章", "下一頁"... cho mục lục và điều hướng;
// - khối chữ dài nhất trong trang là nội dung chương.
const bookIdOf = (path) => { const m = path.match(/^\/(\d{5,})(\/|$)/); return m ? m[1] : ''; };
const isBookPath = (path) => /^\/\d{5,}\/?$/.test(path);
const chapterRe = (bookId) => new RegExp('^/' + bookId + '/[\\w-]+\\.html$');
const sameHost = (u) => u.host.replace(/^(www|m)\./, '') === location.host.replace(/^(www|m)\./, '');
const urlOf = (a) => { try { return new URL(a.getAttribute('href'), location.href); } catch (e) { return null; } };
const linkByText = (re, exclude) => {
  for (const a of document.querySelectorAll('a[href]')) {
    if (!re.test(txt(a))) continue;
    const u = abs(a.getAttribute('href'));
    if (u && u !== location.href && (!exclude || !exclude(u))) return u;
  }
  return null;
};
const NEXT_PAGE = /^(下一頁|下一页|下頁|下页|›|»|>|Next)$/i;
const SEARCH_INPUT =
  'form input[type=search], form input[name=kw], form input[name=keyword], form input[name=q], ' +
  'form input[name=searchkey], form input[name=key], form input[type=text]';
