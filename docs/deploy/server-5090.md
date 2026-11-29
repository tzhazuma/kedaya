# 校内服务器 5090 部署（KedaYa API）

> 2026-11-29 实跑记录。这台机器在校内网段，Windows 侧通过 aTrust 才能连；
> WSL 直连不通（隧道在 Windows 侧），所以部署脚本走 **Windows 的 ssh + 密钥**。

## 连上去

```powershell
ssh -i "$env:USERPROFILE\.ssh\id_ed25519_kimi_5090" tangzh@10.19.138.148
```

- 服务器 shell 是 **zsh**：带 `*` 的命令要用 `bash -c` 或先 `setopt nullglob`，
  否则 `no matches found` 会把后续命令截断。
- 远端脚本用 `scp` 传上去再 `bash /tmp/x.sh`，别在 PowerShell 里拼引号。

## 现状（已验证）

| 组件 | 状态 |
| --- | --- |
| 代码 | `/home/tangzh/kedaya-new`（git，跟随 `main`） |
| 旧目录 | `/home/tangzh/kedaya`（保留回滚；备份 `kedaya-backup-*.tgz`） |
| API | systemd **user** unit `kedaya-api.service`，`WorkingDirectory=…/services/api` |
| 数据库 | 本机 PostgreSQL 16，库 `kedaya`，13 份迁移已应用 |
| 运行时 | Node 24 / npm 11 / Docker 29 |
| 公网 | systemd **user** unit `kedaya-tunnel.service`（cloudflared quick tunnel → `127.0.0.1:3000`） |
| 鉴权 | 所有 `/api/v1/*` 需要 `x-edge-token`（值在 `services/api/.env` 的 `API_EDGE_TOKEN`） |

`GET /api/v1/health` **不存在**（404 是正常）。判断服务活着看：
带 token 请求 `/api/v1/auth/cas/login-url` 返回 400 `CAMPUS_CAS_SERVICE 未配置`，
说明请求已穿过边缘鉴权并进入业务层。

## 升级步骤（已验证）

```bash
# 1) 备份代码（数据库 schema 未变时可跳过 pg_dump）
cd ~ && tar --exclude='kedaya/node_modules' --exclude='kedaya/dist' -czf kedaya-backup-$(date +%Y%m%d-%H%M).tgz kedaya

# 2) 拉新代码（保持 .env 不变）
rm -rf ~/kedaya-new && git clone --depth 1 https://github.com/tzhazuma/kedaya.git ~/kedaya-new
cp ~/kedaya/services/api/.env ~/kedaya-new/services/api/.env

# 3) 安装 + 生成令牌 + 构建
cd ~/kedaya-new && npm ci --no-audit --no-fund && npm run tokens && npm run build -w @kedaya/api

# 4) 切换（unit 只改 WorkingDirectory；回滚就是改回去再 restart）
sed -i 's#^WorkingDirectory=.*#WorkingDirectory='"$HOME"'/kedaya-new/services/api#' ~/.config/systemd/user/kedaya-api.service
systemctl --user daemon-reload && systemctl --user restart kedaya-api
```

构建产物固定在 `services/api/dist/services/api/src/main.js`，`node -r ./register-workspace-modules.cjs`
这两个路径不要改：预加载补丁把 `@kedaya/contracts` / `@kedaya/shared` 指到
`dist/packages/*`，否则 Node 会去解析 TS 源码并报 `ERR_MODULE_NOT_FOUND`。

## 公网地址

quick tunnel 的域名**每次重启都会变**，当前地址这样取：

```bash
grep -oE "https://[a-z0-9-]+\.trycloudflare\.com" ~/cf.log | tail -1
curl -s http://127.0.0.1:20245/ready   # {"status":"200","readyConnections":1}
```

要固定域名需要 Cloudflare 命名隧道 + 自有域名（或 Tailscale Funnel），两者都要账号；
在拿到域名之前，客户端应把 API 地址做成可配置项，而不是写死。

## 真实 CAS：当前受阻于「应用未注册」

`.env` 里已按下列方式配置好（2026-11-29）：

```
CAMPUS_CAS_MODE=live
CAMPUS_CAS_URL=https://ids.shanghaitech.edu.cn/authserver
CAMPUS_CAS_SERVICE=<公网地址>/api/v1/auth/cas/callback
```

`GET /api/v1/auth/cas/login-url` 现在会返回可打开的登录地址，但**学校端会拒绝**：

> 统一身份认证 · **应用未注册** · 不允许使用认证服务来认证您访问的目标应用。

也就是说上科大 CAS 有 service 白名单，任意回调都不可用。要真实登录只能：

1. 把上面这个 `CAMPUS_CAS_SERVICE` 提交信息办注册（需要固定的公网域名——quick tunnel
   每次重启都会变，注册前应先解决域名，否则注册完就失效）；
2. 校方放行后，同一接口返回的地址即可正常登录，后端 `/auth/cas/callback` 收 ticket。

在完成第 1 步之前，客户端应当把 CAS 登录标为「待校方注册」，而不是让用户白跳一次。


## 客户端持有会话（替代 CAS 注册的方案）

学校 CAS 有 service 白名单，但这条路不需要我们注册：**每个校园系统访问的都是它自己
已经注册过的 service**。因此客户端内置一个 WebView（桌面端用 `desktop_webview_window`
→ WebView2 / WKWebView / WebKitGTK），用户在窗口里自己登录一次 egate，
cookie 由 WebView 的 profile 目录持久化：

- 登录页「在应用内登录学校账号」→ 打开 `https://egate.shanghaitech.edu.cn/`
- 「校园服务」里每个条目 → 用**同一个 profile** 的窗口打开（`kedaya-campus-webview`）
- 密码可以由 WebView2 自己的密码管理器记住（用户点保存），App 不落明文
- 没有 WebView2 运行时 → 自动退回系统浏览器

限制：会话属于这台设备的那个 WebView profile，换设备要重新登录；
WebView 数据目录随卸载删除。

## 真实邮箱链路（2026-11-29 打通并验证）

`.env` 里补齐了两组配置后，注册验证码与校园邮箱同步都在**真实部署**上跑通：

```
MAIL_TRANSPORT=smtp
SMTP_HOST=smtp.shanghaitech.edu.cn
SMTP_PORT=465
SMTP_SECURE=true
SMTP_FROM=<发信地址>
SMTP_USER=<发信地址>
SMTP_PASS=<客户端专用密码>
MAIL_CREDENTIAL_ENC_KEY=<openssl rand -hex 32>   # AES-256-GCM 主密钥，生成后不要再改
```

实测（公网 API，带 `x-edge-token`）：

| 步骤 | 结果 |
| --- | --- |
| `POST /auth/account/register/code` | 201，**邮件真的发出**，IMAP 立即收到（主题「【可达鸭】注册验证码」） |
| `POST /auth/account/register` | 201，返回 accessToken |
| `POST /mail/account`（imap.shanghaitech.edu.cn:993 + 专用密码） | 201，`status: active`，密码经 AES-256-GCM 落库 |
| `POST /mail/sync` | 201，`scanned=100 matched=21 stored=21` |
| `GET /mail/events` | 200，**21 条真实活动**（青年学者论坛、比亚迪校招、图信中心培训等） |

两个容易踩的坑：

- **没有 SMTP 时验证码只写服务端日志**（`ConsoleMailAdapter`），注册永远收不到邮件；
  生产（`NODE_ENV=production`）没配 SMTP 会直接拒绝启动。
- **没有 `MAIL_CREDENTIAL_ENC_KEY` 时绑定邮箱返回 500 `MAIL_ENC_KEY_MISSING`**；
  这个密钥是加密校园邮箱口令的主密钥，一旦写入并产生数据就不要更换。

## 邮件定时同步（2026-11-29 加入）

此前只有 `POST /mail/sync` 这条手动路径：用户不开 App 就永远不拉新邮件。
现在服务端有 `MailSyncWorker`：

| 配置 | 含义 |
| --- | --- |
| `MAIL_SYNC_WORKER_ENABLED=true` | 打开（默认 **关闭**，避免测试/本地环境悄悄对外连 IMAP） |
| `MAIL_SYNC_WORKER_INTERVAL_MS=1800000` | 间隔，默认 30 分钟；低于 5 分钟按 5 分钟算 |

行为要点：

- 遍历 `MailAccount.status = active` 的账号，逐个调用同一套 `sync`（与手动同步**完全同一条**代码路径）；
- **单个账号失败不影响其它账号**（某人改了密码不该让全站停摆），失败只计入结果、不重试风暴；
- 已 `stale` 的账号不参与；
- 日志走 Nest `Logger`，前缀 `[MailSyncWorker]`；本机 unit 的 `StandardOutput` 没接 journal，
  所以看不到应用日志，验证请看数据库 `MailAccount.lastSyncAt` 是否随间隔更新。

实测（2026-11-29）：把间隔临时设成下限 5 分钟并重启，`lastSyncAt` 从手动同步的
`11:38:10Z` 自动前进到 `11:50:34Z`，`MailEvent` 仍 21 条（没有新邮件时不制造重复）。
验证完已把间隔恢复为 30 分钟。

> 查库用 socket 而不是 TCP：`DATABASE_URL` 是
> `postgresql://tangzh@localhost/kedaya?host=/var/run/postgresql&schema=public`，
> `psql -d kedaya` 走 peer 认证；直接 `psql "$DATABASE_URL"` 会被 `?schema=` 拒绝。

## 邮件标题清洗（2026-11-29）

真实邮件里三类噪声会让活动列表很难看，抽取器已统一处理：

| 噪声 | 例子 | 处理后 |
| --- | --- | --- |
| 转发残留的前导标点 | `-普析通用仪器2027届秋季校园招聘宣讲会` | `普析通用仪器2027届秋季校园招聘宣讲会` |
| 口语前缀 + 标签 + 横线交替 | `就在今天! 【2027届校招宣讲会-43】-比亚迪…` | `比亚迪2027届全球校园招聘` |
| 标题末尾的时间括号 | `…青年学者论坛邀请(11月18日下午13:00)` | `…青年学者论坛邀请` |

实现上把「Re/转发前缀 → 口语时间前缀 → 方括号标签 → 类型前缀 → 前导标点」
放进同一个最多 4 轮的循环（这些前缀会交替出现），末尾时间括号只在括号里
含「时:分」时才删。NFKC 会把全角括号转半角，这是既有行为。

线上重扫验证：清掉该账号的 `MailEvent` 并把 `lastSyncAt` 置空后再同步，
`scanned=100 matched=21 stored=21`，标题里的前导横线与口语前缀都消失了
（仍会有少量正文式噪声，例如「会议手册-…」，属于可接受的残留）。

## 活动 → 日程 → 提醒（2026-11-29 实测闭环）

邮件归一出的活动与活动域是两张表，中间靠显式提升打通。线上实测（`127.0.0.1:3000`）：

| 步骤 | 接口 | 结果 |
| --- | --- | --- |
| 列出邮件活动 | `GET /mail/events` | 200，21 条 |
| 提升为候选活动 | `POST /activities/imports/mail {eventIds:[…]}` | 201，返回 `source: campus-mail` 的 candidate |
| 确认 | `POST /activities/items/:id/confirm` | 200 |
| 看提醒 | `GET /activities/reminders` | **0 条** —— 因为这批活动都已过去 |

再手工建一条 **3 天后**的活动验证提醒：

- `POST /activities/items` → 201（`state: candidate`）
- `POST /activities/items/:id/confirm` → 200
- `GET /activities/reminders` → **1 条**，`remindAt` 正好是开始前 1 小时，`status: pending`

结论与注意事项：

- **已过去的活动确认后不会生成提醒**（这是刻意的，不是漏生成）；邮件同步抓到的多是历史邮件，
  所以「提升 → 确认」之后看不到提醒属正常。
- `confirm` / `imports/mail` 都挂了 `IdempotencyInterceptor`，调用必须带 `Idempotency-Key`，
  否则会被拒。

## 提醒派发（2026-11-29 实测）

`ActivityReminderWorker` 已上线并验证：

```
ACTIVITY_REMINDER_WORKER_ENABLED=true
ACTIVITY_REMINDER_WORKER_INTERVAL_MS=60000   # 默认 60 秒，下限 30 秒
```

实测：把一条 `pending` 提醒的 `remindAt` 调到过去，下一轮后日志出现

```
[ActivityReminderWorker] 提醒派发：抢占 1，送达 1，失败 0，取消 0
```

数据库里该行变成 `sent` 且有 `sentAt`，`Notification` 表新增 1 条站内信。

⚠️ **手动改时间必须写 UTC 朴素值**。`ActivityReminder.remindAt` 是
`timestamp without time zone`，应用层写入的是 UTC 墙钟；用 `now()`（带时区、
会转成本地 20:xx）更新会让它看起来在未来 8 小时，worker 自然抢不到：

```sql
-- 对：UTC 朴素时间
UPDATE "ActivityReminder" SET "remindAt" = (now() at time zone 'utc') - interval '2 minutes'
WHERE status = 'pending';
```

另外应用日志不在 journal 里：unit 的 `StandardOutput=append:%h/api.log`，
排障看 `~/api.log`。

## 边缘鉴权注入代理（2026-11-29 加入）

API 的 `edge-token.middleware.ts` 要求所有 `/api/v1` 请求带 `x-edge-token`，
而客户端**不应该**内嵌这个共享密钥（反编译即泄露）。真实部署里这层通常由
Cloudflare Access / nginx 负责注入；校园服务器上用了一个 30 行的 Node 代理：

```
客户端 → cloudflared → 127.0.0.1:3010（注入 x-edge-token）→ 127.0.0.1:3000
```

- 服务：systemd user unit `kedaya-proxy.service`（`~/kedaya-proxy/proxy.mjs`，无第三方依赖）
- 隧道 `kedaya-tunnel.service` 的 `--url` 已改为 `http://127.0.0.1:3010`
- token 只在服务器侧读取 `services/api/.env`，**不下发**给任何客户端

实测：不带 token 请求代理的 `/api/v1/auth/account/login` 返回 **201**（到业务层），
公网入口同样 201；而直连 3000 仍是 401「缺少或错误的边缘访问令牌」。

> 换隧道域名后记得同步更新客户端构建用的 `KEDAYA_API_BASE_URL`：
> `grep -oE "https://[a-z0-9-]+\.trycloudflare\.com" ~/cf.log | tail -1`

## 让客户端连上真实后端

发布的安装包默认是 `KEDAYA_FLAVOR=mock`（本机数据，不联网）。要连这套服务端：

```bash
# 1) 取当前隧道域名（每次重启都会变）
grep -oE "https://[a-z0-9-]+\.trycloudflare\.com" ~/cf.log | tail -1

# 2) 在本机跑一键脚本（写仓库变量 + dispatch 只构建 Windows）
bash kd-tools/kd-live-build.sh https://<上面那个域名>

# 3) 取产物
gh run download <run-id> -R tzhazuma/kedaya -n kedaya-windows-x64
```

脚本做的事：写 `KEDAYA_FLAVOR=live` 与 `KEDAYA_API_BASE_URL=<域名>` 两个仓库变量，
再 dispatch `mobile-build.yml`（只开 Windows x64）。产物里的客户端会直接打这个域名。

已验证的部分（2026-11-29）：

- 公网不带任何 token 调 `/api/v1/auth/account/login` → **201**，返回用户与 accessToken；
  说明「隧道 → 注入代理 → API」这条链对客户端是可用的（客户端不需要内嵌 edge token）。
- 客户端侧不需要额外鉴权头；登录后可依次调用 `/mail/*`、`/activities/*`。

未验证的部分：live 模式的 Windows 安装包**没有实跑过**（本机没有 Visual Studio，
只能由 CI 构建）。另外 quick tunnel 域名漂移，固定域名之前这个包只能"当次可用"。

## 用一个 tag 产出「连真实后端」的包（推荐）

本机 `gh workflow run` 经常超时（WSL 里 gh 调 API 会卡），所以改成 **tag 触发**：

```
ops/live-api.txt           # 一行：当前隧道地址
mobile-vX.Y.Z-live         # tag 后缀 -live 表示"只构建、不发 Release"
```

`mobile-build.yml` 的 Windows job 在 `-live` tag 下会读 `ops/live-api.txt`，
用 `GITHUB_ENV` 覆盖 `KEDAYA_FLAVOR=live` 与 `KEDAYA_API_BASE_URL=<地址>`；
其他平台仍走仓库变量（默认 mock）。域名变了改那一行文件、重打 tag 即可。

顺带修掉一个静默陷阱：客户端的 `KEDAYA_FLAVOR` 以前只认 `mock/dev/prod`，
写 `live` 会落回 `mock`，包看起来"连后端"其实还是本机数据；现在 `live` 是 `prod` 的别名。

取产物：

```bash
gh run list -R tzhazuma/kedaya --workflow mobile-build.yml --limit 1
gh run download <run-id> -R tzhazuma/kedaya -n kedaya-windows-x64
```

## live 包的现状（2026-11-29，如实记录）

**能工作的部分**

- `-live` tag 能正确读取 `ops/live-api.txt`，`解析 live 配置` 步骤成功；
- Windows job 的 `构建 Windows x64` 成功（产物在 artifact `kedaya-windows-x64`）；
- 公网入口不需要客户端持有 edge token（注入代理已验证：登录 201）。

**没跑通的部分：把 live 产物发布出去**

同一段「上传到 live-build」步骤连续五次失败，试过 pwsh、bash、`secrets.GITHUB_TOKEN`、
`github.token`、幂等 create、去掉中文标题，全部在 runner 上失败；而正式 Release 的
同名 `gh` 调用一直是成功的，所以差异点还没定位（缺 job 日志：本机 gh 调 API 超时，
拿不到 step log）。

**因此 live 包目前只能手动取**：

1. 打开 https://github.com/tzhazuma/kedaya/actions/workflows/mobile-build.yml
2. 找 tag `mobile-v0.3.1-live` 的那次运行（`-live` 后缀不会发正式 Release）
3. 下载 artifact `kedaya-windows-x64`
4. 解压 `kedaya-<version>-windows-x64-portable.zip` 直接运行

live 模式与 mock 的区别只在于 `KEDAYA_FLAVOR=live` + `KEDAYA_API_BASE_URL`，
所以也可以在任何一次本地/CI 构建里手动传这两个 `--dart-define`。

**结论（避免误读）**：客户端连真实后端这件事，服务端一侧（代理注入、公网可达、登录 201）
已经验证；**客户端 live 包本身还没有实跑过**，不能算已验证。
