# 交付状态总览

> 2026-11-28。只写**已验证**的事实；没验证的写「未验证」，做不到的写「不做的原因」。

## 1. 安装包（`mobile-v0.3.0`，已发布）

| 平台 | 资产 | 大小 | 状态 |
| --- | --- | --- | --- |
| Android | `kedaya-0.2.2-android-universal-debug-signed.apk` | 61.1 MB | debug 签名，可装可跑，不能上架 |
| iOS | `kedaya-0.2.2-ios-unsigned.zip` | 11.1 MB | **未签名** `Runner.app`，需在你 Mac 上重签 |
| Windows x64 | `setup.exe` + `portable.zip` | 11.2 / 13.2 MB | 可用，已复制到本机下载目录 |
| Windows arm64 | `portable-experimental.zip` | 12.5 MB | 实验性；tag `mobile-vX.Y.Z-arm64` 触发，PE 架构校验为 0xAA64 |
| Linux x64 | `tar.gz` + `deb` | 19.4 / 15.4 MB | 可用 |
| Linux arm64 | `tar.gz` + `deb` | 19.4 / 15.4 MB | 原生 arm64 runner 构建 |
| macOS arm64 | `dmg` + `zip` | 23.9 / 20.8 MB | 未签名，首次打开需右键 |
| HarmonyOS | `kedaya-0.2.2-harmonyos-release-unsigned.hap` | 26.2 MB | **未签名**，`hdc install` 会被拒；本地构建 `versionName 0.2.2 / versionCode 13` 已核对 |
| 微信小程序 | `miniapp-weapp.zip` | 1.9 MB | 导入开发者工具可用；上传需真实 AppID。0.2.2 起打 `mobile-vX.Y.Z-miniapp` tag 即由 CI 构建并自动入 Release |
| 校验 | `SHA256SUMS` × 4 | — | 全平台 / 鸿蒙 / 小程序 / Windows arm64 各一份 |

`mobile-v0.2.2` 共 **16 份资产**（12 个安装包 + 4 份校验和）。多余的后缀 Release 已清理，
发版只需要三种 tag，产物都并入同一 Release。

0.3.x 相对 0.2.x 的核心变化：**桌面端内置 WebView 持有校园会话**
（`desktop_webview_window`，绕开 CAS 的 service 白名单；ARM64 用空壳包占位并回退系统浏览器）。
0.2.x 相对 0.1.9 的变化集中在 **Flutter 客户端的信息架构与登录体验**：
模块卡片点击直达（不再有「进入模块」二次确认）、`techpie` 不再单独占格子、
场馆页顶部是真实 OA 预约通道、登录页支持内嵌自动取码与整段地址粘贴、
「我的」页改为常规个人中心。服务端唯一改动是 `auth/cas/login-url` 多返回
`service`（回调地址）。详见根目录 `AGENTS.md` 的「Flutter 客户端的信息架构」。

本机 `Downloads/kedaya-dist/` 已下载全部 11 份资产（android / ios / macos / linux / harmonyos / miniapp / checksums），
与 `checksums/SHA256SUMS.txt` 逐一比对**全部一致**（含下载目录里的 Windows 两包）。

macOS / iOS 的本地构建步骤见 `docs/build/apple.md`；鸿蒙见 `docs/build/harmonyos.md`
（注意：`jbr\bin` 必须进 PATH，否则报 `00308018`）；小程序见 `docs/build/miniapp.md`。

### 历史版本 `mobile-v0.1.8` / `mobile-v0.1.9`

0.1.9 共 16 份资产（含 Windows arm64 实验包、鸿蒙 HAP、小程序 zip）；
下表保留 0.1.8 的大小记录供对照。

| 平台 | 资产 | 大小 | 状态 |
| --- | --- | --- | --- |
| Android | `kedaya-0.1.8-android-universal-debug-signed.apk` | 64 MB | debug 签名，可装可跑，不能上架 |
| iOS | `kedaya-0.1.8-ios-unsigned.zip` | 11.7 MB | **未签名** `Runner.app`，需在你 Mac 上重签 |
| Windows x64 | `setup.exe` + `portable.zip` | 11.7 / 13.8 MB | 可用 |
| Windows arm64 | `portable-experimental.zip` | 13.1 MB | 实验性，未真机验证 |
| Linux x64 | `tar.gz` + `deb` | 20.3 / 16.1 MB | 可用 |
| Linux arm64 | `tar.gz` + `deb` | 20.3 / 16.2 MB | 交叉编译 + qemu 跑过 AOT |
| macOS arm64 | `dmg` + `zip` | 25.0 / 21.8 MB | 未签名，首次打开需右键 |
| HarmonyOS | `kedaya-0.2.2-harmonyos-release-unsigned.hap` | 26.2 MB | **未签名**，`hdc install` 会被拒 |
| 微信小程序 | `miniapp-weapp.zip` | 1.9 MB | 导入开发者工具可用；上传需真实 AppID。0.2.2 起打 `mobile-vX.Y.Z-miniapp` tag 即由 CI 构建并自动入 Release |
| 校验 | `SHA256SUMS` × 4 | — | 各平台独立 |

本机 `Downloads/kedaya-dist/` 已下载全部 11 份资产（android / ios / macos / linux / harmonyos / miniapp / checksums），
与 `checksums/SHA256SUMS.txt` 逐一比对**全部一致**（含下载目录里的 Windows 两包）。

macOS / iOS 的本地构建步骤见 `docs/build/apple.md`；鸿蒙见 `docs/build/harmonyos.md`
（注意：`jbr\bin` 必须进 PATH，否则报 `00308018`）；小程序见 `docs/build/miniapp.md`。

## 2. 验证证据（2026-11-28 实跑）

| 包 | 结果 |
| --- | --- |
| `@kedaya/api`（Windows） | **1857 通过 / 0 失败 / 18 跳过**，typecheck 与 lint 通过 |
| `apps/mobile`（Flutter） | **1259 通过 / 0 失败**，`flutter analyze` 0 issue |
| `@kedaya/miniapp` 构建 | `build:weapp` + `verify:weapp` 通过；主包 1.73 MiB（上限 2），22 个分包 |
| HAP | `flutter build hap --release` 通过，`pack.info` 为 `versionName 0.2.2 / versionCode 13` |
| CI `mobile-v0.2.2` | Mobile Build **全部 success**（含 Android，首次因构建失败重推 tag 后通过） |
| CI `main` 后端 | 曾经的 5 个推荐断言失败**根因是时区**：夹具用进程本地时区 `getDay()`，生产按 Asia/Shanghai；UTC 下 F7 硬过滤滤掉全部候选。已改为 `zonedDowAndMinute`，TZ=UTC / New_York / Shanghai / Kiritimati 各跑一遍 94 全过 |

新增测试：`test/application/module_entries_test.dart`（目录过滤与直达）、
`test/domain/cas_callback_test.dart`（授权码提取，含"中文句子不能被当成 code"）。
界面预览用临时 golden 测试渲染成 PNG（`Downloads/kedaya-ui-preview/`），
预览文件与测试均不入库 —— golden 跨平台渲染有差异，不能做 CI 断言。

### 服务端自动化（2026-11-29）

三个"以前需要人肉触发"的环节现在是常驻的，且都在 5090 上实测过：

| 能力 | 开关 | 实测 |
| --- | --- | --- |
| 校园邮箱定时同步 | `MAIL_SYNC_WORKER_ENABLED=true`（默认 30 分钟） | `lastSyncAt` 自动前进，`scanned=100 matched=21` |
| 提醒派发 | `ACTIVITY_REMINDER_WORKER_ENABLED=true`（默认 60 秒） | 日志「抢占 1，送达 1」，提醒变 `sent`，`Notification` 新增 1 条 |
| 邮件标题清洗 | 无（始终生效） | 重扫后前导横线与「就在今天!」消失 |

### 0.3.0 桌面端实测（2026-11-29）

在 Windows 上直接运行 `kedaya-0.3.0-windows-x64-portable.zip` 验证：

- 首页 → 「我的」→「用学校统一身份登录」→「在应用内登录学校账号」，
  应用内**真的**弹出了独立窗口（标题「学校统一身份认证」），
  并加载 `https://egate-new.shanghaitech.edu.cn/index.html#/`
  （页面标题「上海科技大学校园服务平台」）。
- 这条链路不依赖学校为我们注册 CAS service：窗口访问的是 egate 自己的入口，
  会话（cookie）由 WebView2 的 profile 目录持久化，之后「校园服务」里的
  OA / E云课堂 / 教务用同一 profile 打开即可复用。
- 没有 WebView2 运行时或 ARM64 空壳包时，按钮会回退系统浏览器，并在界面上说明。

### 服务端（校内 5090，2026-11-29 实跑）

已升级到 `3fb181c`（0.2.2）并通过 systemd 托管运行；公网经 cloudflared quick tunnel
可达（本机与服务器两侧均验证：带边缘令牌请求业务端点返回业务层 400，而非 404/502）。
数据库仍是本机 PostgreSQL 16 的 13 份迁移，schema 未变，因此本次只换代码。
部署与回滚步骤、当前隧道地址的取法、以及真实 CAS 的结论
见 `docs/deploy/server-5090.md`（CAS 已配置并生成登录地址，但学校返回
「应用未注册」——service 白名单，需信息办注册固定回调后才能真实登录）。

### 2026-11-25 基线

| 包 | 结果 |
| --- | --- |
| `@kedaya/api` | **1842 通过 / 0 失败 / 15 跳过** |
| `@kedaya/web` | **847 通过 / 0 失败** |
| `@kedaya/miniapp` | **1496 通过 / 0 失败** |
| `apps/mobile`（Flutter） | **1251 通过 / 0 失败**，`flutter analyze` 0 issue |
| `@kedaya/miniapp` 构建 | `build:weapp` + `verify:weapp` 通过；主包 1.73 MiB（上限 2） |
| HAP | `flutter build hap --release` 通过，`module.json` 为 `versionName 0.1.8 / versionCode 9` |

2026-11-25 修掉两处「假红灯」：`techpie-arch.spec.ts` 与 `buddy-tokens.test.ts`
用 `/` 比较路径，而 Windows 上 `path.relative` 产出 `\`，于是本地恒红、Linux CI 恒绿。
归一化后本地与 CI 一致，两套测试都是 0 失败。

**仍红的是 CI 侧**：`services/api/test/buddy-http.spec.ts` 4 例依赖真实 Postgres，
本地无库被跳过、CI 跑真库时失败——这不是本地能复现的问题。
`npm run lint -w @kedaya/api` 已于 2026-11-25 清零（6 处死声明，零行为变化）。

## 3. 功能矩阵（按端）

| 能力 | 小程序 | Web | Flutter |
| --- | --- | --- | --- |
| 校园活动：列表 / 详情 / 手动新建 | ✅ | — | ✅ |
| 公众号**单篇**导入 | ✅ | ✅（无状态） | ✅ |
| 公众号**历史页**批量导入 | ✅ | — | ✅ |
| 校园邮箱绑定 / 同步 / 提升 | ✅ | — | ✅ |
| 活动导出日历（ICS） | ✅ | ✅（导出） | ✅ |
| 提醒（站内信） | ✅ | — | ✅ |
| 校园卡：绑定码 / 余额 / 流水 / 付款码 | mock | — | 注入 `KEDAYA_ECARD_BIND_TOKEN` 后可绑定；真实数据需校园网 |
| ELRC 录播 / OA 场馆 / CAS 登录 | — | — | ✅ |
| 知枢五页（日报 / JARVIS / 资料库 / 知乎 / QQ） | ✅ | — | ✅ |

## 4. 明确做不到的（不是「还没做」）

| 事项 | 原因 |
| --- | --- |
| **自动**抓取任意公众号的历史文章 | 微信无公开接口；那一页只存在于微信客户端内部的会话（`wap_sid2`），从外部拿等于逆向客户端。本项目的做法是**解析用户自己保存的页面**，不抓取、不带 Cookie |
| 读取用户关注的公众号列表 | 同上，且微信未开放该数据 |
| 校园卡真实余额（默认构建） | 需要 `secrets.KEDAYA_ECARD_BIND_TOKEN`；且 `ecard.shanghaitech.edu.cn` 在本机被代理伪解析到别的学校（见 `docs/campus-integration-status.md` §3.3 复测），需校园网 |
| 校园邮箱真实同步 | 2026-11-25 实测：`imap.shanghaitech.edu.cn:993` TLS 正常（证书 `*.shanghaitech.edu.cn`，DigiCert），但 `LOGIN` 对 `tangzhh2026@…`、`tangzhh2026`、学号三种用户名都返回 `NO LOGIN Login error or password error` —— **邮箱密码与 eGate 不同，或需要客户端专用密码** |
| 公众号历史列表自动获取 | 微信 4.x 的内置 webview 不开 CDP 调试端口（9222 上是 Edge，不是微信）；手机端需抓包或 root 读缓存，均越界 |
| 小程序上传发布 | 需要真实小程序 AppID + 已备案服务器域名 |
| 微信订阅消息 / APNs / FCM / HMS 真实下发 | 代码与登记流程已有，缺各自的模板 ID、证书与厂商配置 |

## 5. 交给用户的三件事

1. **校内网**跑一次校园卡绑定（`Settings → Secrets` 配 `KEDAYA_ECARD_BIND_TOKEN` 后出包）；
2. **你的 Mac** 上按 `docs/build/apple.md` 重签 iOS / macOS 产物；
3. **微信公众平台**提供小程序 AppID 与备案域名。
