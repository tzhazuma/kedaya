import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:flutter/foundation.dart';

/// 桌面端（Windows / macOS / Linux）的校园网页宿主。
///
/// 用途是**客户端持有会话**：用户在弹出的窗口里自己登录学校页面，
/// WebView2 / WKWebView / WebKitGTK 用自己的 profile 目录持久化 cookie，
/// 于是同一 CAS 域下的其它校园系统再打开时通常已经是登录态。
///
/// 这样就不需要学校为我们的回调注册 service —— 每个站点访问的都是它自己
/// 已经注册过的 service，我们只是那台"浏览器"。
bool get desktopWebViewSupported {
  if (kIsWeb) return false;
  return defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.linux;
}

/// 打开一个校园网页窗口；返回是否真的打开。
///
/// 失败（没有 WebView2 运行时、插件未注册等）时返回 false，
/// 调用方据此回退到系统浏览器 —— **不要**把失败当成"已登录"。
Future<bool> openDesktopCampusWebView(
  String url, {
  required String title,
  String profile = 'kedaya-campus-webview',
}) async {
  final Uri? uri = Uri.tryParse(url);
  if (!desktopWebViewSupported ||
      uri == null ||
      !(uri.isScheme('https') || uri.isScheme('http'))) {
    return false;
  }
  try {
    if (!await WebviewWindow.isWebviewAvailable()) return false;
  } on Object {
    return false;
  }
  try {
    final Webview webview = await WebviewWindow.create(
      configuration: CreateConfiguration(
        title: title,
        windowWidth: 1200,
        windowHeight: 880,
        // cookie / localStorage 都落在这个目录，重启后仍是同一份会话。
        userDataFolderWindows: profile,
      ),
    );
    webview.launch(url);
    return true;
  } on Object {
    return false;
  }
}
