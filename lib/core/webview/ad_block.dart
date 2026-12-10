import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Chặn quảng cáo và trình theo dõi mà không làm chậm trang.
///
/// Vì sao không dùng `contentBlockers` trên Android: plugin xử lý mỗi tài
/// nguyên (ảnh, script, css...) bằng một request HEAD đồng bộ để đoán loại tài
/// nguyên trước khi tải, nên trang chậm hẳn đi. Trên Android, việc chặn do một
/// script chạy từ đầu trang đảm nhận (xem [userScripts]): chặn script/iframe
/// quảng cáo trước khi chúng chạy, nên các request dây chuyền phía sau cũng
/// không xảy ra. Trên iOS/macOS, `contentBlockers` được WebKit biên dịch thành
/// luật native nên rất nhanh: dùng cả hai.
abstract final class AdBlock {
  static const groupName = 'adblock';

  /// Tên miền quảng cáo/theo dõi. Chặn cả tên miền con.
  /// Không thêm tên miền mà đăng nhập hay xác minh cần đến
  /// (accounts.google.com, challenges.cloudflare.com, facebook.com...).
  static const Set<String> hosts = {
    // Google
    'doubleclick.net', 'googlesyndication.com', 'googleadservices.com', 'googletagservices.com',
    'googletagmanager.com', 'google-analytics.com', 'adservice.google.com', 'adservice.google.com.vn',
    'fundingchoicesmessages.google.com', 'imasdk.googleapis.com',
    // Mạng quảng cáo phổ biến
    'amazon-adsystem.com', 'adnxs.com', 'criteo.com', 'criteo.net', 'taboola.com', 'outbrain.com',
    'pubmatic.com', 'rubiconproject.com', 'openx.net', 'smartadserver.com', 'adform.net', 'teads.tv',
    'media.net', 'mgid.com', 'revcontent.com', 'yieldmo.com', 'sharethrough.com', 'casalemedia.com',
    'indexww.com', '33across.com', 'lijit.com', 'sovrn.com', 'adsrvr.org', 'bidswitch.net',
    'moatads.com', 'doubleverify.com', 'adsafeprotected.com', 'serving-sys.com', 'zedo.com',
    'inmobi.com', 'valueimpression.com', 'cpmstar.com', 'an.yandex.ru', 'mc.yandex.ru',
    // Quảng cáo bật lên, chuyển hướng
    'popads.net', 'popcash.net', 'propellerads.com', 'propellerclick.com', 'adsterra.com',
    'adsterratech.com', 'exoclick.com', 'exosrv.com', 'juicyads.com', 'onclickads.net',
    'onclkds.com', 'hilltopads.net', 'clickadu.com', 'adcash.com', 'bidvertiser.com', 'a-ads.com',
    'coinzilla.com', 'trafficjunky.net', 'trafficstars.com', 'admaven.com', 'ad-maven.com',
    'richpush.co', 'pushame.com', 'monetag.com', 'galaksion.com', 'clickaine.com', 'tsyndicate.com',
    // Theo dõi
    'scorecardresearch.com', 'quantserve.com', 'hotjar.com', 'connect.facebook.net', 'clarity.ms',
    'mixpanel.com', 'segment.io', 'branch.io', 'adjust.com', 'appsflyer.com',
    // Việt Nam
    'admicro.vn', 'adtima.vn', 'eclick.vn', 'ambientplatform.vn', 'vads.vn', 'adnet.vn', 'tpmedia.online',
    // Trung Quốc
    'pos.baidu.com', 'cpro.baidustatic.com', 'hm.baidu.com', 'cnzz.com', 'umeng.com', 'mediav.com',
    'tanx.com', 'alimama.com', 'gdt.qq.com', 'e.qq.com',
    // Đài Loan, Nhật (gặp nhiều trên trang truyện chữ phồn thể)
    'tamedia.com.tw', 'holmesmind.com', 'ucfunnel.com', 'ad2iction.com', 'ssp.hinet.net', 'accucdp.net',
    'genieesspv.jp',
    'genieessp.com',
    'gssprt.jp',
    'geniee.jp',
    'im-apps.net',
    'onead.com.tw',
    'tenmax.io',
    'clickforce.com.tw',
    'scupio.com', 'adgeek.net', 'track.91app.io', 'tracking-client.91app.com', 'stat.gn01.top',
    'static.cloudflareinsights.com',
  };

  /// Phần tử quảng cáo ẩn bằng CSS. Chỉ dùng bộ chọn chắc chắn là quảng cáo
  /// để không vô tình ẩn nội dung thật.
  static const _hideSelectors = [
    'ins.adsbygoogle',
    '.adsbygoogle',
    '[id^="google_ads_iframe"]',
    '[id^="div-gpt-ad"]',
    'iframe[id^="aswift_"]',
    'iframe[src*="doubleclick.net"]',
    'iframe[src*="googlesyndication.com"]',
    '[data-ad-slot]',
    '[data-ad-client]',
    '.ad-banner',
    '.ads-banner',
  ];

  /// Tên miền [host] (hoặc tên miền cha của nó) có trong danh sách chặn.
  static bool isAdHost(String host, [Set<String> extra = const {}]) {
    var h = host.toLowerCase();
    while (true) {
      if (hosts.contains(h) || extra.contains(h)) return true;
      final dot = h.indexOf('.');
      if (dot < 0) return false;
      h = h.substring(dot + 1);
    }
  }

  static bool isAdUrl(Uri? url, [Set<String> extra = const {}]) {
    final host = url?.host;
    return host != null && host.isNotEmpty && isAdHost(host, extra);
  }

  /// Script chặn, chạy trước mọi script của trang, ở mọi khung (iframe).
  static List<UserScript> userScripts([Set<String> extra = const {}]) => [
    UserScript(
      groupName: groupName,
      source: _script(extra),
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
      forMainFrameOnly: false,
    ),
  ];

  /// Luật chặn native của WebKit (chỉ iOS/macOS; Android trả về rỗng, lý do ở
  /// đầu lớp). Biểu thức của WebKit không hỗ trợ `|` nên mỗi tên miền một luật.
  static List<ContentBlocker> contentBlockers([Set<String> extra = const {}]) {
    if (!_isApple) return const [];
    return [
      for (final host in {...hosts, ...extra})
        ContentBlocker(
          trigger: ContentBlockerTrigger(urlFilter: '^https?://([^/:]+\\.)?${RegExp.escape(host)}[/:]'),
          action: ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
        ),
    ];
  }

  static bool get _isApple =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS);

  /// Số mục đã chặn trên trang đang mở (script đặt vào `window.__adb`).
  static Future<int> blockedCount(InAppWebViewController controller) async {
    try {
      final v = await controller.evaluateJavascript(source: 'window.__adb ? window.__adb.count : 0');
      return v is num ? v.toInt() : int.tryParse('$v') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static final Map<String, String> _scriptCache = {};

  static String _script(Set<String> extra) {
    final key = (extra.toList()..sort()).join(',');
    return _scriptCache[key] ??= _buildScript(extra);
  }

  // Giữ script nhỏ, không vòng lặp nặng: mỗi lần kiểm tra chỉ là vài lần tra Set.
  static String _buildScript(Set<String> extra) =>
      '''
(function () {
  if (window.__adb) return;
  var H = new Set(${jsonEncode([...hosts, ...extra])});
  var n = 0;
  var hit = function () { n++; };
  var bad = function (u) {
    if (!u) return false;
    var h;
    try { h = new URL(String(u), location.href).hostname; } catch (e) { return false; }
    while (h) {
      if (H.has(h)) return true;
      var i = h.indexOf('.');
      if (i < 0) return false;
      h = h.slice(i + 1);
    }
    return false;
  };
  window.__adb = { get count() { return n; }, bad: bad };

  // 1. Ẩn khung quảng cáo bằng CSS (rẻ nhất, không cần chờ DOM).
  try {
    var st = document.createElement('style');
    st.textContent = ${jsonEncode('${_hideSelectors.join(',')}{display:none!important}')};
    (document.head || document.documentElement).appendChild(st);
  } catch (e) {}

  // 2. Script/iframe quảng cáo do JavaScript chèn vào: không cho đặt src.
  var guard = function (proto) {
    var d = Object.getOwnPropertyDescriptor(proto, 'src');
    if (!d || !d.set) return;
    Object.defineProperty(proto, 'src', {
      configurable: true, enumerable: d.enumerable, get: d.get,
      set: function (v) { if (bad(v)) { hit(); return; } d.set.call(this, v); }
    });
  };
  // Ảnh: chặn pixel theo dõi (new Image().src = ...).
  try {
    guard(HTMLScriptElement.prototype);
    guard(HTMLIFrameElement.prototype);
    guard(HTMLImageElement.prototype);
  } catch (e) {}
  try {
    var sa = Element.prototype.setAttribute;
    Element.prototype.setAttribute = function (k, v) {
      if ((this instanceof HTMLScriptElement || this instanceof HTMLIFrameElement || this instanceof HTMLImageElement) &&
          String(k).toLowerCase() === 'src' && bad(v)) { hit(); return; }
      return sa.call(this, k, v);
    };
  } catch (e) {}

  // 2b. document.write: script chèn kiểu này chạy ngay lập tức, trước khi
  // MutationObserver kịp gỡ, và iframe about:blank nó tạo ra không được tiêm
  // script chặn. Lọc thẳng chuỗi HTML trước khi ghi.
  try {
    var tagRe = /<(script|iframe|img)\\b[^>]*?\\bsrc\\s*=\\s*["']?([^"'\\s>]+)[^>]*>(?:[\\s\\S]*?<\\/\\1\\s*>)?/gi;
    var strip = function (html) {
      var s = String(html);
      if (s.indexOf('src') < 0) return s;
      return s.replace(tagRe, function (m, t, src) { if (bad(src.replace(/&amp;/g, '&'))) { hit(); return ''; } return m; });
    };
    var dw = document.write, dwl = document.writeln;
    document.write = function () { return dw.apply(document, Array.prototype.map.call(arguments, strip)); };
    document.writeln = function () { return dwl.apply(document, Array.prototype.map.call(arguments, strip)); };
  } catch (e) {}

  // 3. Script/iframe quảng cáo có sẵn trong HTML: gỡ trước khi chạy.
  var drop = function (el) {
    if (el.tagName === 'SCRIPT') el.type = 'javascript/blocked';
    if (el.parentNode) el.parentNode.removeChild(el);
    hit();
  };
  var check = function (el) {
    var t = el.tagName;
    if ((t === 'SCRIPT' || t === 'IFRAME') && bad(el.getAttribute('src'))) { drop(el); return; }
    if (el.firstElementChild) {
      var list = el.querySelectorAll('script[src],iframe[src]');
      for (var i = 0; i < list.length; i++) if (bad(list[i].getAttribute('src'))) drop(list[i]);
    }
  };
  try {
    new MutationObserver(function (records) {
      for (var r = 0; r < records.length; r++) {
        var added = records[r].addedNodes;
        for (var j = 0; j < added.length; j++) if (added[j].nodeType === 1) check(added[j]);
      }
    }).observe(document, { childList: true, subtree: true });
  } catch (e) {}

  // 4. Request ngầm tới máy chủ quảng cáo.
  try {
    var f = window.fetch;
    if (f) window.fetch = function (input, init) {
      var u = input && typeof input === 'object' && 'url' in input ? input.url : input;
      if (bad(u)) { hit(); return Promise.reject(new TypeError('blocked')); }
      return f.call(this, input, init);
    };
    var xo = XMLHttpRequest.prototype.open, xs = XMLHttpRequest.prototype.send;
    XMLHttpRequest.prototype.open = function (m, u) { this.__adbBad = bad(u); return xo.apply(this, arguments); };
    XMLHttpRequest.prototype.send = function () {
      if (this.__adbBad) { hit(); var x = this; setTimeout(function () { x.dispatchEvent(new Event('error')); }, 0); return; }
      return xs.apply(this, arguments);
    };
    if (navigator.sendBeacon) {
      var sb = navigator.sendBeacon.bind(navigator);
      navigator.sendBeacon = function (u, d) { if (bad(u)) { hit(); return true; } return sb(u, d); };
    }
  } catch (e) {}

  // 5. Cửa sổ bật lên tới trang quảng cáo.
  try {
    var wo = window.open;
    window.open = function (u) {
      if (bad(u)) { hit(); return null; }
      return wo.apply(window, arguments);
    };
  } catch (e) {}

  // 6. Giả lập API quảng cáo để trang không báo lỗi hay chờ quảng cáo tải.
  try {
    if (!window.adsbygoogle) window.adsbygoogle = { loaded: true, push: function () {} };
    if (!window.googletag) window.googletag = { cmd: { push: function () {} } };
  } catch (e) {}
})();
''';
}
