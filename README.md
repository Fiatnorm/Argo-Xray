# Argo-Xray · AGX v2026.12.17.03

Argo-Xray 在 Debian 或 Ubuntu 上部署基于 Cloudflare Tunnel 的 Xray 服务，提供节点与订阅管理、WARP 分流、流量统计和节点备份。

## 支持范围

- Debian / Ubuntu + systemd，amd64 / arm64。
- 固定 Cloudflare Argo Token。
- XTLS/Xray-core 正式稳定版。
- VLESS、VMess、Trojan WebSocket，VLESS XHTTP，Shadowsocks WebSocket。
- 每节点 HTTP CONNECT / SOCKS5 或 IPv4 / IPv6 直连。Cloudflare WARP 可按域名和 geosite 分类分流。
- 原始、Base64、Clash/Mihomo、Sing-box 与 User-Agent 自适应订阅。
- Xray StatsService + SQLite 的每分钟长期流量统计。

服务端使用 Xray，订阅面板同时提供 Sing-box 客户端配置。

## 安装与管理

首次登录 Debian 或 Ubuntu VPS 后，请在 root Shell 执行以下命令。当前提示符为 `root@…#` 时可直接运行。普通用户可通过 `sudo -i`（已配置 sudo）或 `su -` 切换到 root。

最小系统可能没有 `curl`。若看到 `curl: command not found`，先安装 `curl` 和 `ca-certificates`，再下载脚本。下面的命令已包含这一步。

在 Cloudflare 创建固定 Tunnel，准备 Token，将 Public Hostname 的 Service 指向 `http://127.0.0.1:8080`。安装时可修改回源端口，Cloudflare 中的端口也要对应修改。

```bash
release_url='https://raw.githubusercontent.com/Fiatnorm/Argo-Xray/main'
apt-get update &&
  apt-get install -y curl ca-certificates &&
  curl -fsSL --retry 3 --connect-timeout 10 -O "$release_url/argo-xray.sh" &&
  curl -fsSL --retry 3 --connect-timeout 10 -O "$release_url/argo-xray.sh.sha256" &&
  sha256sum -c argo-xray.sh.sha256 &&
  bash argo-xray.sh -i
```

脚本和 SHA256 校验文件均取自 GitHub 仓库的 `main` 分支。进入菜单后选择「1 本地安装」，使用刚校验的脚本。优选入口默认 `www.wto.org:443`，随后询问回源端口。首次默认为 `8080`，重装时回车沿用已保存的端口。

菜单中的 `2 在线安装` 从GitHub 仓库的 `main` 分支下载脚本与 SHA-256 校验文件。组件更新查询官方稳定版，Xray 与随包 geosite 一起校验和更新。版本和本地 Git 标签使用 `YYYY.MM.DD.NN`，当天的首个版本从 `01` 开始。

Ubuntu 或 Debian 的后台更新持有 APT 锁时，安装会等待锁释放，最长约三分钟。新机初始化仍在运行时，可等系统更新完成后重试安装。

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
/usr/local/bin/agx
/usr/local/bin/AGX
```

管理命令和单字母参数支持大小写。例如 `agx -x` 与 `AGX -X` 都执行诊断，`agx -i -f 文件` 与 `AGX -I -F 文件` 都从配置文件安装。

```text
agx         控制中心
agx -n      节点订阅
agx -c      配置中心
agx -a      服务管理
agx -t      流量统计
agx -x      运行诊断
agx -i / AGX -I  项目安装
agx -v      组件更新
agx -k      备份恢复
agx -b      系统工具
agx -u      项目卸载
agx -l      切换语言
agx -f 文件  导入配置
```

## 节点与订阅

在 Cloudflare Zero Trust 的 Tunnel 中，将 Public Hostname 的 Service 设置为 `http://127.0.0.1:8080`，端口取当前 `ORIGIN_PORT`。回源使用 HTTP/1.1，并保留分块传输。客户端到 Cloudflare 使用 TLS，订阅中的 SNI 和 Host 取 Argo 域名，实际拨号地址和端口取优选入口。Cloudflare 边缘到 cloudflared 使用 HTTP/2，cloudflared 再通过 HTTP/1.1 请求回环 Nginx，Nginx 按路径转发至各个回环 Xray 入站。

| 节点 | 传输 | 默认路径 |
| --- | --- | --- |
| VLESS | WebSocket | `/agx-vl` |
| VMess | WebSocket，AES-128-GCM，AlterID 0 | `/agx-vm` |
| Trojan | WebSocket | `/agx-tr` |
| Shadowsocks | WebSocket，TCP，ChaCha20-IETF-Poly1305，Mux 关闭 | `/agx-sh` |
| VLESS | XHTTP，客户端 `packet-up`，HTTP/1.1 回源 | `/agx-xh` |

Nginx 为 WebSocket 转发 Upgrade 请求，为 XHTTP 关闭请求和响应缓冲。XHTTP 入站设置为 `auto`，客户端订阅使用 `packet-up`，避免 TLS 客户端自动选用 `stream-up` 后遇到 HTTP/1.1 回源长上传中断。已有客户端可刷新订阅切换模式。VLESS、VMess 和 Trojan 的 WebSocket 订阅启用 2560 字节 early data。优选入口改端口时，VMess 和其他协议随订阅一起更新。在配置中心修改回源端口后，节点监听端口按配置顺序从新回源端口加 1 起依次分配。随后需同步 Cloudflare 中的 Service 地址。

如果新回源和旧节点、旧回源和新节点互相占用端口，先切换到一段不重叠的回源端口，再切换到目标端口。

Xray 入站使用 HTTP、TLS 和 QUIC 嗅探结果更新目标地址。节点、路由及出站变更优先通过回环 Xray API 增量应用，Nginx 配置变化时平滑重载。修改或删除入站会关闭对应监听，修改前应安排受影响客户端重连。核心静态设置变化或热更新失败时重启 Xray。Cloudflared 服务定义变化时重启隧道。

Xray 记录警告和错误。连接流量通过 StatsService 统计，Nginx 沿用系统的回源访问日志策略。回环代理清除客户端可携带的 `X-Forwarded-For`，避免新版 Xray 按请求记录未受信任的转发头警告。

`nodes.conf` 每行格式：

```text
标签|协议|传输路径|本地端口|节点出站
```

协议为 `vless`、`vmess`、`trojan`、`vless-xhttp`、`shadowsocks`。新安装默认各生成一个节点，标签依次为 AGX-Vl、AGX-Vm、AGX-Tr、AGX-Xh、AGX-Sh。已有标准目录安装沿用当前节点。节点出站接受以下取值：

| 第五字段 | 行为 |
| --- | --- |
| 留空 | 使用全局直连选项 |
| `direct:ipv4` / `direct:ipv6` | 固定此节点的直连地址族 |
| `http://user:pass@host:port` | HTTP CONNECT，只承载 TCP |
| `socks5://user:pass@host:port` | SOCKS5，UDP 取决于代理支持 |

IPv6 代理主机使用方括号，例如 `socks5://user:pass@[2001:db8::1]:1080`。

`agx -n` 按订阅面板、节点链接格式、自适应、Base64、Clash/Mihomo、Sing-box 的顺序显示链接，只为自适应订阅显示一张 QR。原始和 Base64 提供五类节点。Clash/Mihomo 的 XHTTP 节点需要支持该传输的 Mihomo 版本。官方 Sing-box 的传输类型覆盖四类 WebSocket 节点，有兼容节点时提供带 TUN、DNS 和自动选择组的完整客户端配置。纯 XHTTP 配置生成空的 `outbounds` 列表。客户端指纹可在配置中心选择 Chrome 或 Firefox，应用到支持该字段的订阅节点。

`agx -l` 或控制中心 11 可切换简体中文和英文。订阅首页跟随语言设置，也可以直接访问对应语言页面。面板提供复制、打开、下载、浅色/深色主题和订阅资源状态检查。

`agx -c` 的配置导入或 `agx -f <配置文件>` 读取 [配置示例](argo-xray.env.example) 所示格式的全局参数。可只填写需要更新的配置项，例如单独导入 `SERVER` 主机名会沿用当前入口端口。节点通过配置中心或节点备份管理。确认后应用配置，如新增监听端口已被占用，将恢复原配置并保留正在运行的服务。首次安装可使用 `bash argo-xray.sh -i -f <配置文件>`。

## 直连与 WARP

配置中心 12 管理全局直连地址族。默认 `auto` 优先解析 IPv4，生成配置时若只探测到 IPv6 路由则优先解析 IPv6。全局显式设置和节点第五字段各自指定优先地址族。首选地址族解析无结果时查询另一族。

配置中心 9 管理 WARP。新装 SOCKS5 默认为 `40000`，已保存的端口继续沿用。分类由 Xray 发布包的 `geosite.dat` 提供，未知分类会使配置验证失败。

进入「WARP 分流 → 6 节点 WARP 设置」按标签选择节点。默认节点使用全局域名、geosite 和 WARP 地址族。设置独立规则后，该节点只按自己的规则匹配，未命中时沿用原有代理或直连。域名字段单独输入 `all`，可让该节点的所有目的地址都走 WARP。地址族控制域名解析，IP 字面量保持原地址族。「恢复全局设置」清除独立规则。节点规则保存在环境配置的 `WARP_NODE_RULES` 中，节点备份仍保存五字段的 `nodes.conf`；迁移独立规则时另行保留和导入环境配置。

确认导入启用 WARP 的配置后，脚本按需从已校验的同版本 Xray 发布包补齐 `geosite.dat`，验证新配置并安装或启动 WARP SOCKS5。已有 WARP 代理端口需要改变时，应用失败会尝试恢复旧端口。

## 脚本调用量

控制中心页头显示 Abacus 的 `agx/fiatnorm` 累计调用量。常用管理入口尝试计数一次，在线安装重新执行脚本时仅读取数值。卸载和后台定时流量采集不发统计请求。可通过 [Abacus 计数接口](https://abacus.jasoncameron.dev/get/agx/fiatnorm) 查询当前值。

## 流量统计

系统每分钟通过回环 Xray StatsService 读取计数并将增量写入 SQLite。核心重启后，累计值继续保留，后续增量以新进程的计数为基线。

统计 API 固定监听 `127.0.0.1:18086`。定时器使用正在运行的 Xray 可执行文件查询计数。节点入站统计按节点标签汇总，出站统计按出口标签汇总。已有标准目录安装继续使用当前 SQLite 账本。

## 备份与恢复

`agx -k` 用于导出和恢复 AGX 节点归档。完整迁移还需单独保存环境配置、语言和流量数据库。节点 WARP 规则随环境配置保存。

## 与 Argo-Singbox 同机运行

两个项目各自使用独立的管理命令。Argo-Xray 新装默认回源 `8080`、节点 `8081–8085`、统计 API `18086`，与 Argo-Singbox 的默认端口分开。为两个项目分别配置 Tunnel 和 Public Hostname，按各自回源端口映射。Nginx 服务共享，各项目使用自己的配置文件。同机启用 WARP 时，两项目共用官方客户端的 SOCKS5 端口。先启用一个项目，再在另一项目的 WARP 菜单接受共享端口。另一项目使用该端口时，脚本拒绝改写监听端口。

## 问题反馈

遇到安装或连接问题时，先运行 `agx -x`。反馈时可提供脚本版本、系统版本和诊断错误行。

## 许可证

[GNU General Public License v3.0](LICENSE)。

## 致谢

感谢 SBA 和 ArgoX 为实现与行为对照提供参考。 [SBA](https://github.com/fscarmen/sba) · [ArgoX](https://github.com/fscarmen/ArgoX)
