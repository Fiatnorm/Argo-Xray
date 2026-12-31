# AGENTS.md

## 项目边界

- `argo-xray.sh` 是唯一入口。Xray 是唯一服务端核心，隧道使用 cloudflared。保留 Sing-box 客户端订阅格式，禁止引入 Sing-box 服务端安装、配置或核心切换。
- 使用 AGX 独立命名空间。管理命令为 `agx`、`AGX`，项目目录为 `/etc/argo-xray`，主要配置为 `config/argo-xray.env`、`config/nodes.conf`、`config/xray.json`。Nginx 配置为 `/etc/nginx/conf.d/argo-xray.conf`，systemd 单元使用 `argo-xray-core`、`argo-xray-tunnel`、`argo-xray-traffic`。管理操作仅处理本项目拥有的文件、服务和命令。
- `reference/ArgoX/` 为只读参考，只有任务明确要求更新参考版本时才可修改。

## 订阅与配置事务

- 默认入口 `jsdelivr.com:443`。保留五个公开入口，按客户端分配内容。面板与响应头使用项目名，更新间隔 24 小时。
- Mihomo 和 Sing-box 共用广告、大陆域名和大陆 IP 三类规则。公网 DNS 用 DoH，禁止为 IP 分流预解析域名。验证三种地址族和 HTTP 出站限制。
- 配置事务使用非阻塞 `flock`，持锁至快照保存或回滚结束。订阅在同目录暂存，核对节点数后逐文件原子替换。客户端专用文件也要回滚。
- 安装检查或配置应用成功后才替换 `data/last-good.tar`（600）。只收录主配置和节点。诊断仅提示差异文件名，不覆盖手改内容。

## 功能约定

- 保留 VLESS、VMess、Trojan 和 Shadowsocks WS，以及 VLESS XHTTP。订阅提供原始、Base64、Clash/Mihomo、Sing-box 和自适应格式。Shadowsocks 订阅保持禁用多路复用，原始和 Sing-box 用 `mux=0`，Clash/Mihomo 用 `mux: false`。
- `nodes.conf` 固定使用 `标签|协议|路径|端口|节点出站|WARP模式|WARP域名|WARP分类|WARP地址族`，九字段由同一生成流程消费。出站按 WARP 域名/geosite → 节点出站 → 全局直连应用。节点可指定 IPv4/IPv6 直连或 `http://user:pass@host:port`、`socks5://user:pass@host:port`。WARP SOCKS5 默认 `40000`。同机共用 warp-svc，核对监听进程及 IPv4 回环地址。节点按行顺序生成。`global` 和 `off` 末三项留空，`custom` 指定 `warp:ipv4` 或 `warp:ipv6`，独立空规则不继承。手改后运行 `agx -r` 并选择 1。拒绝旧配置和旧备份，不自动迁移。
- 配置事务先验证生成配置。Xray 入站、出站和路由优先经本地 API 热更新，失败时重启核心。仅在 Nginx 或隧道配置变化时分别重载、重启，失败时恢复配置和订阅。
- 公网 IP 按地址族检查路由和源地址，GeoJS 失败再查 ident.me，进程内缓存。
- 流量用当前 Xray 二进制的 `api statsquery` 查询 StatsService，累计增量写入 SQLite。备份恢复只接受 AGX 节点归档。
- 保留安装、更新、诊断、备份恢复、卸载和 64 列中英双语终端。公开命令和单字母选项支持大小写，包括 `AGX -I -F 文件`。界面约定见 [TERMINAL_UI_DESIGN.md](TERMINAL_UI_DESIGN.md)。

## 安全与发布

- 保持 `set -Eeuo pipefail`、LF、变量正确引用和 `mktemp` 临时文件。配置文件权限为 `600`，`config/` 和 `data/` 为 `700`，`subscriptions/` 为 `755`。
- 保留 Token、UUID、域名、端口、节点、代理 URL 和备份归档的严格校验。下载保留超时、重试、反代和 GitHub SHA-256 校验。
- 修改脚本时同步 `VERSION`、README、终端设计稿及 `argo-xray.sh.sha256`。版本按 `YYYY.MM.DD.NN` 编号，每天从 `01` 递增。
- 公共下载和在线安装指向 `Fiatnorm/Argo-Xray` 的 `main` 分支。R2Gate 测试用 `argo-xray.sh` 和 `argo-xray.sh.sha256` 两个独立对象键。提交、推送、建仓或发布须有用户明确授权。

## 验证

- 配置读取和重载测试须覆盖 NUL 字节、旧字段、十进制端口及失败回滚。手改重载失败时保留用户输入，以原运行配置核对恢复后的监听端口。
- 实机核对无变更重载、仅改指纹前后的核心与 Tunnel PID。握手、实际转发和长连接分别记录，注明测试时长。

在仓库根目录用 Bash 和 jq 执行以下检查。

```bash
bash -n argo-xray.sh
sha256sum -c argo-xray.sh.sha256
git diff --check
if grep -n $'\r' argo-xray.sh; then exit 1; fi
bash tests/cli-shortcuts-smoke.sh
bash tests/node-warp-smoke.sh
bash tests/reapply-smoke.sh
```

按改动验证双语切换、非 TTY / `TERM=dumb` / `NO_COLOR` 无 ANSI、严格代理 URL 校验、WARP 与地址族优先级、生成 JSON 可解析、五种节点及 Shadowsocks 订阅约束，并检查服务端仍为单核心。只有在真实 VPS 验证后，才可宣称 systemd、Nginx、Xray、Cloudflare 或公网 WS/XHTTP 已端到端通过。
