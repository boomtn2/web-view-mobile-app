await waitFor(() => {
  const b = document.querySelector('#bookContentBody');
  return (b && txt(b).length > 0) || needsLogin();
}, 10000);

const titles = Array.from(document.querySelectorAll('#bookContent p.book-title')).map(txt);
const body = document.querySelector('#bookContentBody');
let paragraphs = body ? Array.from(body.querySelectorAll('p')).map(txt).filter(t => t) : [];
if (body && !paragraphs.length) {
  paragraphs = body.innerText.split(/\n+/).map(s => s.trim()).filter(Boolean);
}
const chapterTitle = titles[1] || txt(document.querySelector('.chapter-name'));
// Dòng đầu nội dung thường lặp lại tên chương.
if (paragraphs.length && paragraphs[0] === chapterTitle) paragraphs.shift();
const links = Array.from(document.querySelectorAll('a[href]'));
const findNav = (re) => {
  const a = links.find(a => re.test(txt(a)) && chapterPathRe.test(a.getAttribute('href')));
  return a ? abs(a.getAttribute('href')) : null;
};
const next = document.querySelector('#btnNextChapter[href]');
const prev = document.querySelector('#btnPrevChapter[href]');
const bookLink = document.querySelector('.btn-index[href]') || document.querySelector('.top-title a[href]');

return JSON.stringify({
  url: location.href,
  bookTitle: titles[0] || '',
  title: chapterTitle,
  paragraphs,
  nextUrl: next ? abs(next.getAttribute('href')) : findNav(/Chương sau/i),
  prevUrl: prev ? abs(prev.getAttribute('href')) : findNav(/Chương trước/i),
  bookUrl: bookLink ? abs(bookLink.getAttribute('href')) : null,
  loginRequired: needsLogin(),
});
