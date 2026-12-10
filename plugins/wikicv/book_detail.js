// Mục lục do JS của trang tự nạp vào .volume-list, nên cần đợi nó xuất hiện.
await waitFor(() => document.querySelector('.volume-list a[href]') || needsLogin(), 10000);

const field = (label) => {
  const p = Array.from(document.querySelectorAll('.cover-info p')).find(p => txt(p).startsWith(label));
  return p ? txt(p).substring(label.length).trim() : '';
};
const img = document.querySelector('.book-info .cover-wrapper img');
const desc = document.querySelector('.book-desc-detail');
const readBtn = Array.from(document.querySelectorAll('.control-btns a[href]'))
  .find(a => chapterPathRe.test(a.getAttribute('href')));

return JSON.stringify({
  url: location.href,
  title: txt(document.querySelector('.cover-info h2')) || document.title,
  coverUrl: img ? abs(img.getAttribute('src')) : null,
  author: field('Tác giả:'),
  status: field('Tình trạng:'),
  hanViet: field('Hán Việt:'),
  updatedAt: field('Thời gian đổi mới:'),
  latest: field('Mới nhất:'),
  description: desc ? desc.innerText.trim() : '',
  firstChapterUrl: readBtn ? abs(readBtn.getAttribute('href')) : null,
  index: parseIndex(),
  loginRequired: needsLogin(),
});
