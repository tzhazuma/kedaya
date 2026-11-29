/// `desktop_webview_window` 的空壳替身。
///
/// 真插件的 C++ 部分在 Windows **ARM64** 上编不过（GitHub 的
/// `windows-11-vs2026-arm` runner 构建失败），而这个平台我们仍然要出包。
/// ARM64 workflow 用 `dependency_overrides` 指向本包：
///
/// - API 形状与 0.3.2 一致，Dart 侧照常编译；
/// - `isWebviewAvailable()` 恒为 false，调用方会回退到系统浏览器
///   （`lib/platform/desktop_webview.dart` 已经写了这条回退，不会假装成功）。
library;

/// 与真插件的配置类型同名同构，只保留我们用到的字段。
class CreateConfiguration {
  const CreateConfiguration({
    this.windowWidth = 1280,
    this.windowHeight = 720,
    this.title = '',
    this.userDataFolderWindows = 'webview_window_WebView2',
  });

  final int windowWidth;
  final int windowHeight;
  final String title;
  final String userDataFolderWindows;
}

/// 窗口句柄：空壳里 `launch` 什么都不做。
class Webview {
  const Webview();

  void launch(String url, {bool triggerOnUrlRequestEvent = true}) {}
}

class WebviewWindow {
  const WebviewWindow._();

  /// 没有原生实现，一律当作不可用。
  static Future<bool> isWebviewAvailable() async => false;

  static Future<Webview> create({CreateConfiguration? configuration}) async =>
      const Webview();
}

/// 标题栏子窗口在空壳里不存在。
bool runWebViewTitleBarWidget(List<String> args) => false;
