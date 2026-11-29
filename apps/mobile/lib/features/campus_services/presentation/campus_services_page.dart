import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_providers.dart';
import '../../../domain/ports/webview_port.dart';
import '../../../platform/desktop_webview.dart';
import '../../../platform/system_browser.dart';
import '../../../presentation/components/kedaya_shell.dart';
import '../../../presentation/theme/kedaya_theme_extension.dart';
import '../../../presentation/theme/kedaya_tokens.dart';
import '../../campus_web/presentation/campus_web_page.dart';
import '../domain/campus_service.dart';

/// 校园服务直达：打开学校公开入口，不代持任何会话。
class CampusServicesPage extends ConsumerWidget {
  const CampusServicesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final KedaYaColors colors = context.kedayaColors;
    final Map<CampusServiceGroup, List<CampusService>> groups =
        groupCampusServices(campusServices);

    return KedaYaPageScaffold(
      title: '校园服务',
      child: ListView(
        children: <Widget>[
          const _CampusAccountEntries(),
          const SizedBox(height: KedaYaTokens.space4),
          Text(
            '登录在学校页面内完成，本机不保存校园会话。'
            '桌面端若没有内嵌浏览器，会退化为复制链接。',
            style: TextStyle(
              fontSize: KedaYaTokens.fontSizeXs,
              color: colors.textMuted,
              height: KedaYaTokens.lineHeightNormal,
            ),
          ),
          const SizedBox(height: KedaYaTokens.space4),
          for (final MapEntry<CampusServiceGroup, List<CampusService>> entry
              in groups.entries) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(
                left: KedaYaTokens.space1,
                bottom: KedaYaTokens.space2,
              ),
              child: Text(
                entry.key.label,
                style: TextStyle(
                  fontSize: KedaYaTokens.fontSizeSm,
                  fontWeight: KedaYaTokens.fontWeightSemibold,
                  color: colors.textMuted,
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < entry.value.length; i++) ...<Widget>[
                    _ServiceRow(
                      service: entry.value[i],
                      onOpen: () => _open(context, ref, entry.value[i]),
                      onCopy: () => _copy(context, ref, entry.value[i]),
                    ),
                    if (i != entry.value.length - 1)
                      Divider(
                        height: 0.5,
                        thickness: 0.5,
                        color: colors.border,
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: KedaYaTokens.space4),
          ],
        ],
      ),
    );
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    CampusService service,
  ) async {
    // 移动端用内嵌 WebView（可注入同源抓取桥）；桌面/鸿蒙没有该插件，
    // 走下面的"打开一次性 URL / 复制链接"降级。
    if (service.id == 'facility' &&
        !kIsWeb &&
        campusWebSupported(defaultTargetPlatform)) {
      await context.push('/oa-gym');
      return;
    }
    if (service.id == 'elrc' &&
        !kIsWeb &&
        campusWebSupported(defaultTargetPlatform)) {
      await context.push('/elrc');
      return;
    }
    if (!kIsWeb && campusWebSupported(defaultTargetPlatform)) {
      await context.push(
        '/campus-web?url=${Uri.encodeComponent(service.url)}'
        '&title=${Uri.encodeComponent(service.name)}',
      );
      return;
    }
    // 桌面端：用**应用内**的 WebView 窗口打开（客户端持有会话），
    // 同一个 profile 目录会持久化 cookie，所以登录一次之后，
    // 其它校园系统再打开时通常已是登录态。没有 WebView2 时才退回系统浏览器。
    if (desktopWebViewSupported &&
        await openDesktopCampusWebView(
          service.url,
          title: service.name,
        )) {
      return;
    }
    if (await openInSystemBrowser(service.url)) return;
    final WebViewPort port = ref.read(webViewProvider);
    final bool opened = await port.openOneTimeUrl(service.url);
    if (!context.mounted) return;
    if (!opened) {
      await ref.read(shareProvider).copyToClipboard(service.url);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(campusServiceFallbackMessage(service))),
      );
    }
  }

  Future<void> _copy(
    BuildContext context,
    WidgetRef ref,
    CampusService service,
  ) async {
    await ref.read(shareProvider).copyToClipboard(service.url);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已复制「${service.name}」链接')),
    );
  }
}

/// 校园账号相关入口（原 `techpie` 模块的四个能力，并入校园服务）。
///
/// 用户关心的是"查余额""打开 E 云课堂"，而不是这些功能来自哪个项目，
/// 因此不再单独设一个「TechPie 整合」模块。
class _CampusAccountEntries extends StatelessWidget {
  const _CampusAccountEntries();

  static const List<({IconData icon, String title, String subtitle, String route})>
      _entries =
      <({IconData icon, String title, String subtitle, String route})>[
    (
      icon: Icons.credit_card_outlined,
      title: '校园卡',
      subtitle: '余额、流水与付款码（独立 OPENID 通道）',
      route: '/campus-card',
    ),
    (
      icon: Icons.public_outlined,
      title: '校园系统安全直连',
      subtitle: '换一次性票据后打开，登录在学校页面里自己完成',
      route: '/techpie/webview',
    ),
    (
      icon: Icons.link_outlined,
      title: '校园系统绑定',
      subtitle: '查看绑定、发起绑定、解绑与手动续期',
      route: '/techpie/bindings',
    ),
    (
      icon: Icons.checklist_outlined,
      title: '能力清单',
      subtitle: '哪些可用、哪些需要绑定，以及还没做的原因',
      route: '/techpie/capabilities',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final KedaYaColors colors = context.kedayaColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(
            left: KedaYaTokens.space1,
            bottom: KedaYaTokens.space2,
          ),
          child: Text(
            '我的校园账号',
            style: TextStyle(
              fontSize: KedaYaTokens.fontSizeSm,
              fontWeight: KedaYaTokens.fontWeightSemibold,
              color: colors.textMuted,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: <Widget>[
              for (int i = 0; i < _entries.length; i++) ...<Widget>[
                _EntryRow(entry: _entries[i]),
                if (i != _entries.length - 1)
                  Divider(height: 0.5, thickness: 0.5, color: colors.border),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry});

  final ({IconData icon, String title, String subtitle, String route}) entry;

  @override
  Widget build(BuildContext context) {
    final KedaYaColors colors = context.kedayaColors;
    return InkWell(
      onTap: () => context.push(entry.route),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: KedaYaTokens.space4,
          vertical: KedaYaTokens.space3,
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colors.brandSoft,
                borderRadius: BorderRadius.circular(9),
              ),
              alignment: Alignment.center,
              child: Icon(entry.icon, size: 18, color: colors.brandStrong),
            ),
            const SizedBox(width: KedaYaTokens.space3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    entry.title,
                    style: TextStyle(
                      fontSize: KedaYaTokens.fontSizeMd,
                      color: colors.text,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    entry.subtitle,
                    style: TextStyle(
                      fontSize: KedaYaTokens.fontSizeXs,
                      color: colors.textMuted,
                      height: KedaYaTokens.lineHeightNormal,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: colors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow({
    required this.service,
    required this.onOpen,
    required this.onCopy,
  });

  final CampusService service;
  final VoidCallback onOpen;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final KedaYaColors colors = context.kedayaColors;
    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: KedaYaTokens.space4,
          vertical: KedaYaTokens.space3,
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colors.brandSoft,
                borderRadius: BorderRadius.circular(9),
              ),
              alignment: Alignment.center,
              child: Text(
                service.name.substring(0, 1),
                style: TextStyle(
                  fontSize: KedaYaTokens.fontSizeSm,
                  fontWeight: KedaYaTokens.fontWeightSemibold,
                  color: colors.brandStrong,
                ),
              ),
            ),
            const SizedBox(width: KedaYaTokens.space3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    service.name,
                    style: TextStyle(
                      fontSize: KedaYaTokens.fontSizeMd,
                      color: colors.text,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    service.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: KedaYaTokens.fontSizeXs,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: '复制链接',
              onPressed: onCopy,
              icon: Icon(Icons.link, size: 18, color: colors.textMuted),
            ),
            Icon(Icons.chevron_right, size: 18, color: colors.textMuted),
          ],
        ),
      ),
    );
  }
}

/// 建议路由。
const String campusServicesRoutePath = '/campus-services';

/// 供 `app_router.dart` 使用的路由。
List<RouteBase> campusServicesRoutes() => <RouteBase>[
      GoRoute(
        path: campusServicesRoutePath,
        name: 'campus-services',
        builder: (BuildContext context, GoRouterState state) =>
            const CampusServicesPage(),
      ),
    ];
