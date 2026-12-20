/// JavaScript điều khiển giao diện web chatgpt.com.
///
/// ChatGPT thay đổi giao diện khá thường xuyên: khi tính năng dịch hỏng,
/// thường chỉ cần cập nhật các selector trong [_lib].
library;

const _lib = r'''
const q = (sel) => { for (const s of sel) { const el = document.querySelector(s); if (el) return el; } return null; };
const COMPOSER = ['#prompt-textarea', '#mobile-composer-prompt', 'div[contenteditable="true"][id*="prompt"]', 'form div[contenteditable="true"]', 'form textarea'];
const SEND = ['button[data-testid="send-button"]', '#composer-submit-button', 'button[aria-label*="Send" i]', 'button[aria-label*="Gửi" i]'];
const STOP = ['button[data-testid="stop-button"]', 'button[aria-label*="Stop" i]', 'button[aria-label*="Dừng" i]'];
// Giao diện cũ: data-message-author-role; giao diện mobile mới: li[data-message-role] có
// data-message-complete khi đã trả lời xong.
const assistantMessages = () =>
  Array.from(document.querySelectorAll('[data-message-author-role="assistant"], [data-message-role="assistant"]'));
const messageText = (el) => {
  if (!el) return '';
  const md = el.querySelector('[data-assistant-markdown-root], .markdown') || el;
  return md.innerText.trim();
};
const stillWriting = (el) => !!el && el.hasAttribute('data-message-role') && !el.hasAttribute('data-message-complete');
const composerText = (box) => (box.tagName === 'TEXTAREA' ? box.value : box.innerText).trim();
''';

/// Trạng thái trang: đã có ô nhập chưa, số câu trả lời, có đang sinh chữ không.
const stateScript =
    '''
$_lib
const msgs = assistantMessages();
const last = msgs[msgs.length - 1];
// Câu trả lời là thông báo lỗi của ChatGPT ("temporarily experiencing issues"...), không phải bản dịch.
const failed = last && last.hasAttribute('data-conversation-recovery') ? (last.innerText || '').trim() : null;
const loginBtn = document.querySelector('[data-testid="login-button"]');
return JSON.stringify({
  ready: !!q(COMPOSER),
  assistantCount: msgs.length,
  generating: !!q(STOP) || (!failed && stillWriting(last)),
  lastText: failed ? '' : messageText(last),
  failed,
  loggedOut: !!loginBtn,
});
''';

/// Nhập [text] vào ô chat rồi gửi. Tham số: `text`.
const sendScript =
    '''
$_lib
const ticket = window.__readerSend = {};
const cancelled = () => window.__readerSend !== ticket;
const aborted = JSON.stringify({ok:false});
if (!q(COMPOSER)) return JSON.stringify({ ok: false, error: 'Không tìm thấy ô nhập của ChatGPT.' });
// Tìm lại ô nhập mỗi lần: lúc trang hydrate, React có thể thay phần tử khác.
const fill = () => {
  const box = q(COMPOSER);
  if (!box) return;
  box.focus();
  if (box.tagName === 'TEXTAREA') {
    const setter = Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype, 'value').set;
    setter.call(box, text);
    box.dispatchEvent(new Event('input', { bubbles: true }));
  } else {
    // Ô nhập là ProseMirror (contenteditable): insertText giữ được xuống dòng.
    document.execCommand('selectAll', false, null);
    document.execCommand('delete', false, null);
    document.execCommand('insertText', false, text);
  }
};
const sleep = (ms) => new Promise(r => setTimeout(r, ms));
const before = assistantMessages().length;
const pending = () => { const box = q(COMPOSER); return box ? composerText(box) : ''; };
const sent = () => pending() === '' || assistantMessages().length > before;
// Trang vừa tải xong có thể chưa gắn sự kiện (hydrate) nên lần bấm đầu bị bỏ qua: thử lại vài lần.
for (let attempt = 0; attempt < 4; attempt++) {
  if (cancelled()) return aborted;
  if (pending() === '') fill();
  let btn = null;
  const end = Date.now() + 10000;
  while (Date.now() < end) {
    if (cancelled()) return aborted;
    btn = q(SEND);
    if (btn && !btn.disabled) break;
    await sleep(200);
  }
  if (cancelled()) return aborted;
  if (btn && !btn.disabled) {
    btn.click();
  } else {
    q(COMPOSER)?.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', code: 'Enter', keyCode: 13, which: 13, bubbles: true }));
  }
  for (let i = 0; i < 15 && !sent(); i++) await sleep(200);
  if (sent()) return JSON.stringify({ ok: true });
  await sleep(1500);
}
return JSON.stringify({ ok: false, error: 'Không gửi được tin nhắn tới ChatGPT.' });
''';

const stopReplyScript =
    _lib +
    r'''
window.__readerSend = null;
q(STOP)?.click();
return JSON.stringify({});
''';
