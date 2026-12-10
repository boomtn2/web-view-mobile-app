// Tìm ô tìm kiếm, điền query. Form GET: trả về URL kết quả; form POST: báo để app gửi form.
const input = document.querySelector(SEARCH_INPUT);
if (!input || !input.form) return JSON.stringify({ ok: false });
const form = input.form;
input.value = query;
input.dispatchEvent(new Event('input', { bubbles: true }));
const method = (form.getAttribute('method') || 'get').toLowerCase();
if (method === 'get') {
  const params = new URLSearchParams(new FormData(form)).toString();
  const action = new URL(form.getAttribute('action') || location.href, location.href);
  return JSON.stringify({ ok: true, url: action.origin + action.pathname + '?' + params });
}
return JSON.stringify({ ok: true, url: null });
