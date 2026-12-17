# AGENTS.md

## 项目边界

本仓库是单内核 `Argo-Xray`。入口固定为 `argo-xray.sh`，运行时只允许安装 Xray 与 cloudflared，不得重新加入 Sing-box 服务端核心、Sing-box 服务端配置或核心切换。

`reference/ArgoX/` 是只读参考树，除非任务明确要求更新参考版本，否则不得修改、删除或提交其内容。

## 固定命名

- 项目标识：`AGX`
- 管理命令：`agx`、`AGX`
- 工作目录：`/etc/argo-xray`
- 配置：`/etc/argo-xray/config/argo-xray.env`
- 核心配置：`/etc/argo-xray/config/xray.json`
- Nginx：`/etc/nginx/conf.d/argo-xray.conf`
- 服务：`argo-xray-core`、`argo-xray-tunnel`、`argo-xray-traffic`
- 仓库：`Fiatnorm/Argo-Xray`

保留 AGX 的独立命名空间。不得复用 Argo-Singbox 的目录、服务或命令。

## 功能合同

- 支持 VLESS、VMess、Trojan WS、VLESS XHTTP、Shadowsocks WS。
- `nodes.conf` 固定为 `标签|协议|路径|端口|节点出站`，五字段均由同一生成流程消费。
- 保留原始、Base64、Clash/Mihomo、Sing-box、自适应订阅；Sing-box 订阅是客户端输出格式，不代表安装 Sing-box 服务端核心。
- 支持每节点 HTTP CONNECT / SOCKS5 URL 和 IPv4 / IPv6 直连。代理采用 `http://user:pass@host:port` 或 `socks5://user:pass@host:port`。保持 `WARP 域名/geosite → 节点出站 → 全局直连` 顺序。
- 保留 Xray StatsService + SQLite 长期计数，查询必须使用当前 Xray 二进制的 `api statsquery`。
- 保留安装、更新、诊断、备份恢复、卸载及 64 列中英双语终端 UI；唯一删除的原双内核功能是核心切换。
- 备份恢复只接受 AGX 节点归档。管理操作仅处理本项目拥有的文件、服务与命令。

- 公开单字母参数及安装时的配置文件选项支持大小写，示例为 `agx -x`、`AGX -X` 和 `AGX -I -F 文件`。WARP SOCKS5 默认端口为 `40000`，同机启用时共享官方监听。

## 安全与发布

- 保持 `set -Eeuo pipefail`、LF 行尾、变量正确引用、`mktemp` 临时文件、配置 `600`、`config/data` 为 `700`、`subscriptions` 为 `755`。
- Token、UUID、域名、端口、节点与备份归档继续执行原有严格校验。
- 下载遵循超时、重试、反代与 GitHub SHA256 校验。
- 修改脚本时同步 `VERSION`、README、终端设计稿和 `argo-xray.sh.sha256`。
- 版本号与本地 Git 标签统一使用 `YYYY.MM.DD.NN`，同一天从 `01` 开始递增。
- 公开下载和在线安装使用 GitHub 的 `main` 分支。测试用 R2Gate 使用独立的 `argo-xray.sh` 和 `argo-xray.sh.sha256` 对象键。
- 未经用户明确要求，不提交、推送、建仓或发布。

## 最低验证

```bash
bash -n argo-xray.sh
sha256sum -c argo-xray.sh.sha256
git diff --check
if grep -n $'\r' argo-xray.sh; then exit 1; fi
```

还必须检查：脚本不存在 Sing-box 服务端配置/安装/切换代码；双语可切换；代理 URL 校验严格；WARP 分类和出站地址族按优先级生成；非 TTY、`TERM=dumb`、`NO_COLOR` 无 ANSI；生成 JSON 可解析；五类节点及三类订阅中的 Shadowsocks `mux=0` 约束保持。

没有真实 VPS 时，不得宣称 systemd、Nginx、Xray、Cloudflare 或公网 WS/XHTTP 已端到端通过。
