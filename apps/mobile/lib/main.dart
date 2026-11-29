import 'app/bootstrap.dart';

/// 可达鸭 · Flutter 原生端入口（iOS / Android / 鸿蒙 / 桌面）。
///
/// 启动时序**只**在 `app/bootstrap.dart` 里实现（冻结契约 §8），
/// 本文件刻意保持为空壳，避免出现第二份启动逻辑。
///
/// 桌面端会把命令行参数传下去：`desktop_webview_window` 需要靠它
/// 判断当前进程是不是它自己的 WebView 子窗口进程。
Future<void> main(List<String> args) async {
  await bootstrap(args: args);
}
