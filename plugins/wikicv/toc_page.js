// Chuyển sang trang mục lục khác bằng chính hàm loadBookIndex của trang.
// Tham số: start, size.
if (typeof loadBookIndex !== 'function') throw new Error('Trang không có hàm loadBookIndex');
const vl = document.querySelector('.volume-list');
const before = vl ? vl.innerHTML : '';
loadBookIndex(start, size, false);
await waitFor(() => {
  const v = document.querySelector('.volume-list');
  return v && v.innerHTML !== before && v.querySelector('a[href]');
}, 10000);
return JSON.stringify(parseIndex());
