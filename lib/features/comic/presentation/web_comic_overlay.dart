import 'dart:convert';
import 'dart:ui' show Size;

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../domain/comic_text.dart';
import 'comic_view.dart' show overlayRect;

/// Một ảnh trên trang web đem đi dịch: [id] gắn vào thẻ `<img data-ctid>`.
typedef WebComicImage = ({String id, String url});

/// Dịch truyện tranh ngay trên trang web đang mở trong trình duyệt của app:
/// lấy các ảnh lớn trên trang, rồi phủ bản dịch lên từng ảnh bằng một lớp
/// `<div>` đặt đè (không sửa ảnh gốc; tắt dịch là gỡ lớp phủ).
class WebComicOverlay {
  WebComicOverlay(this._c);

  final InAppWebViewController _c;

  /// Ảnh truyện trên trang (đủ lớn, không phải ảnh nhúng), theo thứ tự trên
  /// trang, và ngôn ngữ trang khai báo (`<html lang>`).
  Future<({String lang, List<WebComicImage> images})> collect() async {
    final r = await _c.callAsyncJavaScript(functionBody: _collectJs);
    final j = jsonDecode(r?.value as String? ?? '{}') as Map<String, dynamic>;
    return (
      lang: j['lang'] as String? ?? '',
      images: [
        for (final e in (j['images'] as List? ?? const []).cast<Map<String, dynamic>>())
          (id: e['id'] as String, url: e['src'] as String),
      ],
    );
  }

  /// Phủ bản dịch của [page] lên ảnh [id] (gọi lại mỗi khi có thêm bản dịch).
  Future<void> apply(String id, ComicPageText page) async {
    final size = Size(page.width.toDouble(), page.height.toDouble());
    final bubbles = [
      for (final b in page.bubbles)
        if (b.translation?.isNotEmpty ?? false) _bubbleJson(b, size),
    ];
    await _c.evaluateJavascript(source: '$_runtimeJs;window.__ct.apply(${jsonEncode(id)}, ${jsonEncode(bubbles)});');
  }

  Future<void> setHidden(bool hidden) =>
      _c.evaluateJavascript(source: 'window.__ct && window.__ct.hide(${hidden ? 'true' : 'false'});');

  Future<void> clear() => _c.evaluateJavascript(source: 'window.__ct && window.__ct.clear();');

  static Map<String, Object> _bubbleJson(ComicBubble b, Size size) {
    final r = overlayRect(b, size);
    String css(int argb) => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return {
      'l': r.left / size.width,
      't': r.top / size.height,
      'w': r.width / size.width,
      'h': r.height / size.height,
      'text': b.translation!,
      'fill': css(b.fill),
      'ink': css(b.ink),
      'busy': b.busy,
    };
  }
}

const _collectJs = r'''
const out = [];
const minW = Math.min(300, innerWidth * 0.5);
let n = Number(document.documentElement.getAttribute('data-ctn') || '0');
// <amp-img> (trang AMP) chỉ sinh <img> bên trong khi sắp cuộn tới: lấy chính amp-img.
for (const img of document.querySelectorAll('img, amp-img')) {
  if (img.tagName === 'IMG' && img.parentElement && img.parentElement.tagName === 'AMP-IMG') continue;
  const r = img.getBoundingClientRect();
  if (r.width < minW || r.height < 120) continue;
  // Ảnh lười tải: link thật nằm ở data-src / data-original, src chỉ là ảnh chờ.
  const lazy = img.getAttribute('data-src') || img.getAttribute('data-original') || '';
  const raw = lazy && !lazy.startsWith('data:') ? lazy : (img.currentSrc || img.src || img.getAttribute('src') || '');
  if (!raw || raw.startsWith('data:') || raw.startsWith('blob:')) continue;
  let id = img.getAttribute('data-ctid');
  if (!id) { id = 'ct' + (++n); img.setAttribute('data-ctid', id); }
  try { out.push({ id, src: new URL(raw, location.href).href }); } catch (e) {}
}
document.documentElement.setAttribute('data-ctn', String(n));
return JSON.stringify({ lang: document.documentElement.lang || '', images: out });
''';

/// Lớp phủ: mỗi ảnh một khung `position:absolute` bám theo vị trí ảnh (đặt
/// lại khi trang đổi kích thước / ảnh tải xong), các khung chữ đặt theo tỉ lệ.
/// Cỡ chữ tự co cho vừa khung.
const _runtimeJs = r'''
if (!window.__ct) (function () {
  const entries = new Map();
  let hidden = false;
  const fit = (el) => {
    let lo = 5, hi = Math.max(6, Math.min(40, el.clientHeight));
    const ok = (s) => { el.style.fontSize = s + 'px'; return el.scrollHeight <= el.clientHeight + 1 && el.scrollWidth <= el.clientWidth + 1; };
    if (!ok(lo)) return;
    while (hi - lo > 0.5) { const m = (lo + hi) / 2; if (ok(m)) lo = m; else hi = m; }
    el.style.fontSize = lo + 'px';
  };
  // Khung phủ gắn vào khung chứa ảnh (offsetParent), ngay trên ảnh: popup và thanh
  // công cụ cố định của trang vẫn nằm trên bản dịch như nằm trên ảnh.
  const place = (e) => {
    if (!e.img.isConnected) { e.box.remove(); entries.delete(e.id); return; }
    let host = e.img.offsetParent || document.body;
    let x, y;
    if (host === document.body || getComputedStyle(host).position === 'static') {
      // Khung chứa không định vị được (vd. <td>): đặt theo toạ độ trang.
      host = document.body;
      const r = e.img.getBoundingClientRect();
      x = r.left + scrollX; y = r.top + scrollY;
    } else {
      x = e.img.offsetLeft; y = e.img.offsetTop;
    }
    if (e.box.parentElement !== host) host.appendChild(e.box);
    const w = e.img.offsetWidth, h = e.img.offsetHeight;
    e.box.style.display = hidden || w < 1 ? 'none' : 'block';
    const key = [x, y, w, h].map(Math.round).join(',');
    if (key === e.key) return;
    e.key = key;
    Object.assign(e.box.style, { left: x + 'px', top: y + 'px', width: w + 'px', height: h + 'px' });
    for (const el of e.box.children) fit(el.firstChild);
  };
  const relayout = () => entries.forEach(place);
  addEventListener('resize', relayout);
  addEventListener('load', relayout, true);
  try { new ResizeObserver(relayout).observe(document.body); } catch (e) {}
  const timer = setInterval(relayout, 1200);
  window.__ct = {
    apply(id, bubbles) {
      const img = document.querySelector('[data-ctid="' + id + '"]');
      if (!img) return;
      let e = entries.get(id);
      if (!e) {
        const box = document.createElement('div');
        box.style.cssText = 'position:absolute;z-index:1;pointer-events:none;';
        e = { id, img, box, key: '' };
        entries.set(id, e);
      }
      e.box.textContent = '';
      for (const b of bubbles) {
        const el = document.createElement('div');
        el.style.cssText = 'position:absolute;display:flex;align-items:center;justify-content:center;box-sizing:border-box;' +
          'left:' + (b.l * 100) + '%;top:' + (b.t * 100) + '%;width:' + (b.w * 100) + '%;height:' + (b.h * 100) + '%;border-radius:30%;' +
          (b.busy
            ? 'background:' + b.fill + 'c7;backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);'
            : 'background:' + b.fill + ';box-shadow:0 0 4px 1px ' + b.fill + ';');
        const t = document.createElement('div');
        t.textContent = b.text;
        t.style.cssText = 'width:100%;height:100%;padding:6%;box-sizing:border-box;overflow:hidden;display:flex;align-items:center;' +
          'justify-content:center;text-align:center;font-family:Roboto,"Noto Sans",sans-serif;font-weight:600;line-height:1.15;' +
          'letter-spacing:-0.2px;word-break:normal;overflow-wrap:normal;color:' + b.ink + ';' +
          (b.busy ? 'text-shadow:1px 1px 0 ' + b.fill + ',-1px -1px 0 ' + b.fill + ',1px -1px 0 ' + b.fill + ',-1px 1px 0 ' + b.fill + ';' : '');
        el.appendChild(t);
        e.box.appendChild(el);
      }
      e.key = '';
      place(e);
    },
    hide(v) { hidden = v; relayout(); },
    clear() { clearInterval(timer); entries.forEach((e) => e.box.remove()); entries.clear(); delete window.__ct; },
  };
})()
''';
