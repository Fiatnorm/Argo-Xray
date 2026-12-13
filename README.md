# Argo-Xray · AXR v2026.12.13.01

Argo-Xray 是从 ArgoFusion v2.16.1 拆出的单内核项目。使用固定 Cloudflare Tunnel Token 和 Xray，提供五种节点、订阅、WARP 分流、长期流量统计、诊断、节点备份与恢复。

## 项目结构

- `argo-xray.sh`：唯一安装与管理入口。
- `argo-xray.env.example`：配置格式示例。
- `argo-xray.sh.sha256`：入口脚本校验值。
- `reference/ArgoX/`：Xray 路线的只读参考代码；不得随主项目修改。
- `TERMINAL_UI_DESIGN.md`：64 列终端 UI 合同。
- `AGENTS.md`：工程、验证和发布约束。

原始 ArgoFusion 工作区及其 `ArgoX/` 参考树不会被本项目自动移动、删除或覆盖。

## 支持范围

- Debian / Ubuntu + systemd，amd64 / arm64。
- 固定 Cloudflare Argo Token。
- XTLS/Xray-core 正式稳定版。
- VLESS、VMess、Trojan WebSocket，VLESS XHTTP，Shadowsocks WebSocket。
- 每节点 SOCKS5、Cloudflare 官方 WARP SOCKS5 分流。
- 原始、Base64、Clash/Mihomo、Sing-box 与 User-Agent 自适应订阅。
- Xray StatsService + SQLite 的每分钟长期流量统计。

不支持 Sing-box 服务端核心，也不提供核心切换。项目仍生成 Sing-box 客户端订阅；这是通用订阅输出，不代表安装 Sing-box 代理核心。

## 安装与管理

在 Cloudflare 将 Argo-Xray 的 Public Hostname 指向 `http://127.0.0.1:8080`。从 R2Gate 下载并校验安装脚本，进入菜单后选择 `1 本地安装`。

```bash
release_url='https://r2gate.fiatnorm.pp.ua'
curl -fsSL --retry 3 --connect-timeout 10 -O "$release_url/argo-xray.sh" &&
  curl -fsSL --retry 3 --connect-timeout 10 -O "$release_url/argo-xray.sh.sha256" &&
  sha256sum -c argo-xray.sh.sha256 &&
  sudo bash argo-xray.sh -i
```

菜单中的 `2 在线更新` 从同一 R2Gate 地址下载脚本与 SHA-256 校验文件。版本和本地 Git 标签使用 `YYYY.MM.DD.NN`，当天的首个版本从 `01` 开始。

安装后的主要路径：

```text
/etc/argo-xray/argo-xray.sh
/etc/argo-xray/bin/xray
/etc/argo-xray/bin/cloudflared
/etc/argo-xray/config/argo-xray.env
/etc/argo-xray/config/nodes.conf
/etc/argo-xray/config/xray.json
/etc/argo-xray/data/traffic.db
/etc/argo-xray/subscriptions/
/etc/nginx/conf.d/argo-xray.conf
/etc/systemd/system/argo-xray-core.service
/etc/systemd/system/argo-xray-tunnel.service
/etc/systemd/system/argo-xray-traffic.service
/etc/systemd/system/argo-xray-traffic.timer
/usr/local/bin/ax
/usr/local/bin/AX
```

管理入口：

```text
ax         控制中心
ax -n      节点订阅
ax -c      配置中心
ax -a      服务管理
ax -t      流量统计
ax -x      运行诊断
ax -i      项目安装
ax -v      组件更新
ax -k      创建备份 / 恢复配置
ax -b      系统工具 (BBR / DD)
ax -u      项目卸载
```

## 节点与订阅

在 Cloudflare Zero Trust 的 Tunnel 中，将 Public Hostname 的 Service 设置为 `http://127.0.0.1:8080`，端口取当前 `ORIGIN_PORT`。回源使用 HTTP/1.1，并保留分块传输。客户端到 Cloudflare 使用 TLS，订阅中的 SNI 和 Host 取 Argo 域名，实际拨号地址和端口取优选入口。Cloudflare 边缘到 cloudflared 使用 HTTP/2，cloudflared 再通过 HTTP/1.1 请求回环 Nginx，Nginx 按路径转发至各个回环 Xray 入站。

| 节点 | 传输 | 默认路径 |
| --- | --- | --- |
| VLESS | WebSocket | `/argo-vl` |
| VMess | WebSocket，AES-128-GCM，AlterID 0 | `/argo-vm` |
| Trojan | WebSocket | `/argo-tr` |
| Shadowsocks | WebSocket，ChaCha20-IETF-Poly1305，Mux 关闭 | `/argo-sh` |
| VLESS | XHTTP，`mode=auto`，HTTP/1.1 回源 | `/argo-xh` |

Nginx 为 WebSocket 转发 Upgrade 请求，为 XHTTP 关闭请求和响应缓冲。VLESS、VMess 和 Trojan 的 WebSocket 订阅启用 2560 字节 early data。优选入口改端口时，VMess 和其他协议随订阅一起更新。修改回源端口后需同步 Cloudflare 中的 Service 地址，各节点监听端口继续使用 `nodes.conf` 中的值。

`nodes.conf` 每行格式：

```text
标签|协议|传输路径|本地端口|SOCKS5
```

协议为 `vless`、`vmess`、`trojan`、`vless-xhttp`、`shadowsocks`。新安装默认各生成一个节点；升级不会向已有节点文件静默插入新节点。

`ax -n` 按订阅面板、节点链接格式、自适应、Base64、Clash/Mihomo、Sing-box 的顺序显示链接，只为自适应订阅显示一张 QR。原始和 Base64 提供五类节点。Clash/Mihomo 的 XHTTP 节点需要支持该传输的 Mihomo 版本。官方 Sing-box 的传输类型覆盖四类 WebSocket 节点，XHTTP-only 配置会生成空的 `outbounds` 列表。客户端指纹可在配置中心选择 Chrome 或 Firefox，应用到支持该字段的订阅节点。

`ax -c` 的配置导入读取 `argo-xray.env` 格式的全局参数。可只填写需要更新的配置项，节点仍通过配置中心或节点备份管理。导入前校验格式和端口，确认后才应用。

## 流量统计

ArgoX 在需要展示流量时调用当前 Xray 进程的 `api statsquery`，并在当次命令内汇总内存计数。Argo-Xray 使用相同 API 读取回环 `StatsService` 的非重置计数，每分钟计算增量并写入 SQLite。进程重启后，账本延续累计值，并以新的进程启动标识计算增量。

节点入站统计按节点标签汇总。共享的 direct、WARP 和 SOCKS5 出站计数按出口汇总。

## 从 ArgoFusion 迁移

两个新项目不会自动接管 `/etc/afs`，避免拆分时误停或覆盖现有 ArgoFusion。推荐流程：

1. 在旧项目执行 `af -k` 备份 `nodes.conf`。
2. 停止旧项目，确认目标端口和 Nginx 配置不冲突。
3. 安装 Argo-Xray，重新填写 Token、域名、UUID、优选入口和 WARP 参数。
4. 使用 `ax -k` 恢复节点备份，再执行 `ax -x`。

### 与 Argo-Singbox 同机运行

两个项目使用独立的 R2 文件名和管理命令。Argo-Xray 新装默认回源 `8080`、节点 `8081–8085`、统计 API `18086`，与 Argo-Singbox 的默认端口分开。已有 Argo-Xray 安装沿用原端口。为两个项目分别配置 Tunnel 和 Public Hostname，按各自回源端口映射。Nginx 服务共享，各项目使用自己的配置文件。

## 验证边界

本地最低验证：

```bash
bash -n argo-xray.sh
sha256sum -c argo-xray.sh.sha256
grep -n $'\r' argo-xray.sh && exit 1 || true
```

本地可使用 Nginx 和 Xray 验证回源。VPS 上的 systemd、Cloudflare Tunnel 及公网 WS/XHTTP 仍需在目标环境实测。
