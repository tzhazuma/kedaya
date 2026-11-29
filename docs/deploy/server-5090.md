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

## 仍未配置（真实登录的前提）

`.env` 里**没有** `CAMPUS_*`：CAS 登录会直接 400。真实启用需要：

```
CAMPUS_CAS_MODE=live
CAMPUS_CAS_URL=https://ids.shanghaitech.edu.cn/authserver
CAMPUS_CAS_SERVICE=<公网地址>/api/v1/auth/cas/callback
```

`CAMPUS_CAS_SERVICE` 必须是校方认可的回调；改完重启 `kedaya-api`，
用 `curl -H "x-edge-token: …" .../auth/cas/login-url` 应返回可打开的登录地址。
