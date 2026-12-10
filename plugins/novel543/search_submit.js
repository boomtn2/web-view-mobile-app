// Gửi form tìm kiếm (form POST). Tham số: query.
const input = document.querySelector(SEARCH_INPUT);
input.value = query;
const form = input.form;
setTimeout(() => { if (form.requestSubmit) form.requestSubmit(); else form.submit(); }, 0);
return JSON.stringify({ ok: true });
