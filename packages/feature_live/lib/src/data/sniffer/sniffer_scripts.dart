/// 注入 WebView 的嗅探脚本。
///
/// 采用「页面加载完成后注入 + 定时扫描」策略，兼容官方 webview_flutter：
/// 1. Hook fetch / XHR / HTMLMediaElement.src / createObjectURL / iframe.src；
/// 2. 扫描 DOM、页面 HTML 与 performance resource entries（可回溯已加载的 m3u8）；
/// 3. 通过 JavaScriptChannel `LjyLiveSniff` 回传 `{type, url, page, source}`。
const String kSnifferScript = r'''
(function () {
  var CHANNEL = 'LjyLiveSniff';
  var MEDIA = /https?:\/\/[^\s"'<>\\]+?\.(?:m3u8|flv|mp4)(?:\?[^\s"'<>\\]*)?/gi;
  var seen = window.__ljySeen || (window.__ljySeen = {});
  function send(type, url, extra) {
    try {
      if (!url) return;
      url = String(url)
        .replace(/\\\//g, '/')
        .replace(/\\u002F/gi, '/')
        .replace(/&amp;/g, '&')
        .replace(/[,;)\]}>]+$/, '');
      if (type === 'media' && !/\.(m3u8|flv|mp4)(\?|$)/i.test(url)) return;
      var key = type + '|' + url;
      if (seen[key]) return;
      seen[key] = 1;
      var msg = {
        type: type,
        url: url,
        page: location.href,
        source: (extra && extra.source) || ''
      };
      if (window[CHANNEL] && window[CHANNEL].postMessage) {
        window[CHANNEL].postMessage(JSON.stringify(msg));
      }
    } catch (e) {}
  }
  function scanText(text, source) {
    if (!text || typeof text !== 'string') return;
    var match;
    MEDIA.lastIndex = 0;
    while ((match = MEDIA.exec(text)) !== null) {
      send('media', match[0], { source: source });
    }
  }
  function scanResourceEntries() {
    try {
      var entries = performance.getEntriesByType('resource') || [];
      for (var i = 0; i < entries.length; i++) {
        var name = entries[i].name || '';
        if (/\.(m3u8|flv|mp4)(\?|$)/i.test(name)) send('media', name, { source: 'resource' });
      }
    } catch (e) {}
  }
  function scanDom() {
    try {
      var nodes = document.querySelectorAll('video, video source, a[href], iframe[src], embed[src], object[data]');
      for (var i = 0; i < nodes.length; i++) {
        var el = nodes[i];
        var url = el.currentSrc || el.src || el.href || el.data || '';
        if (!url && el.getAttribute) {
          url = el.getAttribute('src') || el.getAttribute('href') || el.getAttribute('data') || '';
        }
        if (!url) continue;
        if (/\.(m3u8|flv|mp4)(\?|$)/i.test(url)) {
          send('media', url, { source: 'dom' });
        } else if (el.tagName === 'IFRAME' || el.tagName === 'EMBED') {
          send('iframe', url, { source: 'dom' });
        }
      }
      if (document.documentElement && document.documentElement.innerHTML) {
        scanText(document.documentElement.innerHTML, 'html');
      }
    } catch (e) {}
  }
  if (!window.__ljyHooked) {
    window.__ljyHooked = true;
    try {
      var origFetch = window.fetch;
      if (origFetch) {
        window.fetch = function () {
          try {
            var arg = arguments[0];
            var inputUrl = typeof arg === 'string' ? arg : (arg && arg.url);
            if (inputUrl) send('media', inputUrl, { source: 'fetch' });
          } catch (e) {}
          return origFetch.apply(this, arguments);
        };
      }
    } catch (e) {}
    try {
      var origOpen = XMLHttpRequest.prototype.open;
      XMLHttpRequest.prototype.open = function (method, url) {
        try { send('media', String(url || ''), { source: 'xhr' }); } catch (e) {}
        return origOpen.apply(this, arguments);
      };
    } catch (e) {}
    try {
      var mediaDesc = Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, 'src');
      if (mediaDesc && mediaDesc.set) {
        Object.defineProperty(HTMLMediaElement.prototype, 'src', {
          get: mediaDesc.get,
          set: function (value) {
            try { scanText(String(value), 'media'); } catch (e) {}
            return mediaDesc.set.call(this, value);
          }
        });
      }
    } catch (e) {}
    try {
      var origCreate = URL.createObjectURL;
      if (origCreate) {
        URL.createObjectURL = function (obj) {
          try { if (obj && obj.src) scanText(String(obj.src), 'blob'); } catch (e) {}
          return origCreate.apply(this, arguments);
        };
      }
    } catch (e) {}
    try {
      var iframeDesc = Object.getOwnPropertyDescriptor(HTMLIFrameElement.prototype, 'src');
      if (iframeDesc && iframeDesc.set) {
        Object.defineProperty(HTMLIFrameElement.prototype, 'src', {
          get: iframeDesc.get,
          set: function (value) {
            try { if (value) send('iframe', String(value), { source: 'iframe' }); } catch (e) {}
            return iframeDesc.set.call(this, value);
          }
        });
      }
    } catch (e) {}
  }
  scanDom();
  scanResourceEntries();
  if (!window.__ljyTimer) {
    window.__ljyTimer = setInterval(function () {
      scanDom();
      scanResourceEntries();
    }, 1500);
  }
})();
''';

/// 由 Dart 侧定时主动拉取的探测脚本（不依赖页面内 setInterval）。
///
/// iOS 离屏 WKWebView 会节流页面定时器，导致注入脚本的周期扫描失效；
/// 这里由原生侧调用 `runJavaScriptReturningResult` 主动读取 DOM 与资源记录，
/// 返回 JSON 数组：`[{"type":"media|iframe","url":"..."}]`。
const String kSnifferProbeScript = r'''
(function () {
  try {
    var out = [];
    var seen = {};
    var MEDIA = /\.(m3u8|flv|mp4)(\?|$)/i;
    function push(type, raw) {
      if (!raw) return;
      var url = String(raw)
        .replace(/\\\//g, '/')
        .replace(/&amp;/g, '&')
        .trim();
      if (!url) return;
      try { url = new URL(url, location.href).href; } catch (e) {}
      var key = type + '|' + url;
      if (seen[key]) return;
      seen[key] = 1;
      out.push({ type: type, url: url });
    }
    var nodes = document.querySelectorAll('video, video source, iframe[src], embed[src], object[data]');
    for (var i = 0; i < nodes.length; i++) {
      var el = nodes[i];
      var url = el.currentSrc || el.src || el.data || '';
      if (!url && el.getAttribute) {
        url = el.getAttribute('src') || el.getAttribute('data') || '';
      }
      if (!url) continue;
      var tag = (el.tagName || '').toUpperCase();
      if (MEDIA.test(url)) {
        push('media', url);
      } else if (tag === 'IFRAME' || tag === 'EMBED' || tag === 'OBJECT') {
        push('iframe', url);
      }
    }
    try {
      var entries = performance.getEntriesByType('resource') || [];
      for (var j = 0; j < entries.length; j++) {
        var name = entries[j].name || '';
        if (MEDIA.test(name)) push('media', name);
      }
    } catch (e) {}
    try {
      var html = document.documentElement ? document.documentElement.innerHTML : '';
      var re = /https?:\/\/[^\s"'<>\\]+?\.(?:m3u8|flv|mp4)(?:\?[^\s"'<>\\]*)?/gi;
      var match;
      while ((match = re.exec(html)) !== null) push('media', match[0]);
    } catch (e) {}
    return JSON.stringify(out);
  } catch (e) {
    return '[]';
  }
})()
''';
