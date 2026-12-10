/// JavaScript điều khiển giao diện web chatgpt.com.
///
/// ChatGPT thay đổi giao diện khá thường xuyên: khi tính năng dịch hỏng,
/// thường chỉ cần cập nhật các selector trong [_lib].
library;

const _lib = r'''
const q = (sel) => { for (const s of sel) { const el = document.querySelector(s); if (el) return el; } return null; };
const COMPOSER = ['#prompt-textarea', 'div[contenteditable="true"][id*="prompt"]', 'form div[contenteditable="true"]', 'form textarea'];
const SEND = ['button[data-testid="send-button"]', '#composer-submit-button', 'button[aria-label*="Send" i]', 'button[aria-label*="Gửi" i]'];
const STOP = ['button[data-testid="stop-button"]', 'button[aria-label*="Stop" i]', 'button[aria-label*="Dừng" i]'];
const assistantMessages = () => Array.from(document.querySelectorAll('[data-message-author-role="assistant"]'));
const messageText = (el) => {
  if (!el) return '';
  const md = el.querySelector('.markdown') || el;
  return md.innerText.trim();
};
''';

/// Trạng thái trang: đã có ô nhập chưa, số câu trả lời, có đang sinh chữ không.
const stateScript =
    '''
$_lib
const msgs = assistantMessages();
const loginBtn = document.querySelector('[data-testid="login-button"]');
return JSON.stringify({
  ready: !!q(COMPOSER),
  assistantCount: msgs.length,
  generating: !!q(STOP),
  lastText: messageText(msgs[msgs.length - 1]),
  loggedOut: !!loginBtn,
});
''';

/// Nhập [text] vào ô chat rồi gửi. Tham số: `text`.
const sendScript =
    '''
$_lib
const box = q(COMPOSER);
if (!box) return JSON.stringify({ ok: false, error: 'Không tìm thấy ô nhập của ChatGPT.' });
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
// Đợi nút gửi sẵn sàng.
const end = Date.now() + 10000;
let btn = null;
while (Date.now() < end) {
  btn = q(SEND);
  if (btn && !btn.disabled) break;
  await new Promise(r => setTimeout(r, 200));
}
if (btn && !btn.disabled) {
  btn.click();
} else {
  box.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', code: 'Enter', keyCode: 13, which: 13, bubbles: true }));
}
return JSON.stringify({ ok: true });
''';
