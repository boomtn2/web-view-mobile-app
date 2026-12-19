await waitFor(() => document.querySelector('.read-content img[data-src], .read-content img[src]'), 10000);

const images = [];
for (const img of document.querySelectorAll('.read-content img')) {
  const url = imageUrl(img);
  if (url && !images.includes(url)) images.push(url);
}

const bookLink = Array.from(document.querySelectorAll('.breadcrumb a[href], a[href]')).find((a) => {
  const url = urlOf(a);
  return url && isBookPath(new URL(url).pathname);
});
const bookUrl = urlOf(bookLink);
const bookTitle = cleanTitle(txt(bookLink) || '');
const heading = txt(document.querySelector('.chapchange h1, h1'));
const title = txt(document.querySelector('.breadcrumb a.active')) || heading.replace(/^.*?\s-\s*/i, '').trim();
const nextUrl = urlOf(document.querySelector('.navi-change-chapter-btn-next'));
const prevUrl = urlOf(document.querySelector('.navi-change-chapter-btn-prev'));

return JSON.stringify({
  url: location.href,
  title,
  bookTitle,
  paragraphs: [],
  images,
  nextUrl,
  prevUrl,
  bookUrl,
});
