/// 用真实浏览器内核渲染页面并取回 DOM 的兜底能力。
///
/// 部分站点对非浏览器 HTTP 客户端做 TLS / 指纹拦截（如 jytv01 的移动端会直接重置连接），
/// 或列表由前端 JS 动态渲染（SPA 首屏只有空壳），静态请求拿不到场次。
/// 原生端通过隐藏 WebView 加载页面后读取渲染结果，再交给解析器。
abstract interface class PageRenderer {
  /// 当前平台是否支持 WebView 渲染（Web 预览由本地代理的无头浏览器兜底）。
  bool get isSupported;

  /// 加载 [uri] 并等待页面渲染完成，返回渲染后的 HTML；失败返回 null。
  /// [userAgent] 为空时使用默认移动端 UA，部分站点需传桌面 UA 才能拿到完整页面。
  Future<String?> renderHtml(
    Uri uri, {
    Duration timeout = const Duration(seconds: 15),
    String? userAgent,
  });
}
