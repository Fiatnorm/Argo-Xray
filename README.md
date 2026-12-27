# Argo-Xray · AGX v2026.12.27.05

Argo-Xray 用于在 Debian 或 Ubuntu 上部署和管理 Cloudflare Tunnel 节点。脚本安装 Xray 和 cloudflared，通过 Nginx 回源。运行 `agx` 即可管理节点、订阅和服务。

## 支持范围

- **系统**：使用 systemd 的 Debian / Ubuntu，支持 amd64 和 arm64。
- **隧道与协议**：使用 Token 的固定 Cloudflare Tunnel，支持 VLESS、VMess、Trojan 和 Shadowsocks WebSocket，以及 VLESS XHTTP。
- **订阅**：原始节点链接、Base64、Clash/Mihomo、Sing-box 和自动识别客户端的自适应订阅。
- **管理**：支持节点独立出站、WARP 分流、累计流量统计、节点备份和中英文界面。

## 安装与管理

### 首次安装

1. 在 Cloudflare 创建固定 Tunnel，复制 Tunnel Token，并将公开主机名（Public Hostname）的服务地址设为 `http://127.0.0.1:8080`。如需自定义回源端口，请在 Cloudflare 和安装时填写同一端口。
2. 在 VPS 上进入 root Shell（例如运行 `sudo -i`），下载并校验安装脚本。

   ```bash
   base_url='https://raw.githubusercontent.com/Fiatnorm/Argo-Xray/main'
   apt-get update &&
     apt-get install -y curl ca-certificates &&
     curl -fsSL --retry 3 --connect-timeout 10 -O "$base_url/argo-xray.sh" &&
     curl -fsSL --retry 3 --connect-timeout 10 -O "$base_url/argo-xray.sh.sha256" &&
     sha256sum -c argo-xray.sh.sha256 &&
     bash argo-xray.sh -i
   ```

3. 选择「1 本地安装」，输入 Tunnel Token 和公开主机名。UUID 可使用自动生成的值，优选入口默认 `saas.sin.fan:443`，回源端口默认 `8080`。安装完成后运行 `agx -x` 检查服务，再运行 `agx -n` 获取订阅。

### 使用配置文件

复制 [配置示例](argo-xray.env.example)，填写 `ARGO_DOMAIN` 和 `ARGO_TOKEN`，将配置文件保存为 UTF-8，权限设为 `600`。首次安装时删除示例中的 `UUID` 行即可自动生成 UUID。已安装实例可以只导入要修改的字段。

```bash
bash argo-xray.sh -i -f /path/to/argo-xray.env
agx -f /path/to/argo-xray.env
```

### 常用命令

运行 `agx` 打开控制中心。命令和单字母选项支持大小写，例如 `AGX -X`。

| 命令 | 用途 |
| --- | --- |
| `agx -n` / `agx -c` | 获取节点与订阅 / 管理配置、节点和 WARP |
| `agx -r` | 打开配置维护（控制中心 12），选择 1 重载配置、2 导入配置或 0 退出脚本 |
| `agx -a` / `agx -x` | 管理服务 / 运行诊断 |
| `agx -t` / `agx -k` | 查看或重置流量统计 / 备份或恢复节点 |
| `agx -v` / `agx -i` | 更新组件 / 打开安装菜单 |
| `agx -l` / `agx -b` / `agx -u` | 切换语言 / 打开系统工具 / 卸载项目 |

## 节点与订阅

订阅和终端列表按 `nodes.conf` 的行顺序显示。调换行即可排序，无需改端口。

- **管理节点**：在 `agx -c` 中添加、修改或删除节点，保存后同步更新订阅。节点可沿用全局直连，也可单独指定 IPv4 / IPv6 直连、HTTP CONNECT（仅 TCP）或 SOCKS5。
- **导入客户端**：客户端收到订阅名称 `Argo-Xray` 和 24 小时更新间隔。从 `agx -n` 复制对应客户端的订阅地址，粘贴到客户端的订阅导入页面。也可以打开订阅面板，在 Status 页检查订阅是否可访问。
- **选择传输**：VLESS XHTTP 使用 `packet-up`，可通过原始链接、Base64 或支持 XHTTP 的 Mihomo 客户端导入。Sing-box 订阅包含四种 WebSocket 节点。

节点与路由改动优先通过 Xray API 热更新。涉及核心静态设置或热更新失败时会重启 Xray，原核心连接会断开。

## 直连与 WARP

直连默认优先使用 IPv4，仅有 IPv6 路由时使用 IPv6。在「配置中心 → WARP 分流」按域名或 geosite 配置 WARP。命中规则时走 WARP，其余流量使用节点指定出站，未指定时使用全局直连。

新增节点默认跟随全局，修改节点保留分流设置。启用 WARP 后，在「配置中心 → 9 节点 WARP」输入标签，选择 Global、Custom 或 Off，回车保留当前模式。编辑节点代理时输入 Direct 恢复直连。以上关键词不区分大小写。全局停用后所有节点使用常规出站，重新启用时沿用已保存的规则。

### 节点文件

**升级前请先另存主配置和节点文件。** 若节点仍为五字段，或主配置含 `WARP_NODE_RULES`，请用旧版卸载后重新安装，再按下方格式录入。旧归档无法直接恢复。

`/etc/argo-xray/config/nodes.conf` 每行一个节点，格式为 `标签|协议|路径|端口|节点出站|WARP模式|WARP域名|WARP分类|WARP地址族`。行尾的空字段必须保留。若九字段 `custom` 行的第七列仍是 `warp:ipv4` 或 `warp:ipv6`，请将该列移至行尾，域名和分类依次前移一列。

```text
HK01|vless|/hk01|10003|direct|global|||
HK02|vmess|/hk02|10001|direct:ipv4|off|||
US01|trojan|/us01|10002|direct:ipv6|custom|openai.com,chatgpt.com|google|warp:ipv4
US02|vless|/us02|10004|direct|custom|all||warp:ipv6
```

| 第六列 | 行为 | 第七至九列 |
| --- | --- | --- |
| `global` | 跟随全局规则 | 全部留空 |
| `off` | 跳过 WARP | 全部留空 |
| `custom` | 仅使用本节点规则，空规则不匹配流量 | 域名、geosite 分类、`warp:ipv4` 或 `warp:ipv6` |

文件中用逗号分隔域名或分类。匹配全部目标时，第七列写 `all`，第八列留空。

在交互菜单中，`+a.com,-b.com,c.com` 表示添加 a.com、删除 b.com、添加 c.com，重复项会跳过。`None` 清空当前项，`All` 匹配全部目标。首次设置 Custom 默认使用 IPv4，切回 Global 会清除独立规则和出口。

手改 `config/argo-xray.env` 或 `config/nodes.conf` 后执行 `agx -r`（或 `AGX -R`），选择 1 重载配置。重载失败时会保留手改内容。按提示修正后重新加载，再用 `agx -x` 检查服务和握手。

同机部署 AGS 和 AGX 时，回源、节点和统计端口不能互相占用。两者共用同一个 WARP 客户端，启用时请填写相同的代理端口（默认 `40000`）。

## 流量统计与备份

`agx -t` 可查看累计上传、下载及各入站和出站的流量，服务重启后保留历史。`agx -k` 用于导出或恢复节点列表。完整迁移时请另行保存 `config/argo-xray.env`、`config/language` 和 `data/traffic.db`。节点备份包含各节点的 WARP 设置。

## 项目结构

| 仓库路径 | 内容 |
| --- | --- |
| [argo-xray.sh](argo-xray.sh) | 安装与管理入口 |
| [argo-xray.sh.sha256](argo-xray.sh.sha256) | 安装脚本校验文件 |
| [argo-xray.env.example](argo-xray.env.example) | 配置文件示例 |
| [tests/](tests/) | 命令、配置与订阅的回归检查 |

VPS 上的项目目录为 `/etc/argo-xray/`。`bin/` 存放组件，`config/` 存放运行配置和节点，`data/` 存放流量数据库，`subscriptions/` 存放客户端订阅和面板。

## 问题反馈

遇到安装或连接问题时，先以 root 运行 `agx -x`。反馈时附上 AGX 版本、系统版本、复现步骤和诊断错误，提交前请移除 Token、UUID 和订阅地址。[GitHub Issues](https://github.com/Fiatnorm/Argo-Xray/issues)

## 许可证

项目以 [GNU General Public License v3.0](LICENSE) 发布。

## 致谢

- 感谢 [GeoJS](https://www.geojs.io/) 提供公网 IP 和地理信息查询，查询失败时使用 [ident.me](https://api.ident.me/) 回退。
- 感谢 [Abacus](https://v2.jasoncameron.dev/abacus/) 提供脚本执行计数 API。
- 感谢 [ArgoX](https://github.com/fscarmen/ArgoX) 和 [sba](https://github.com/fscarmen/sba) 提供实现参考。

## 免责声明

本程序仅供非营利的学习和了解。请于下载后 24 小时内删除，勿作任何商业用途。代码授权以仓库中的 [GPLv3](LICENSE) 为准。相关文字、数据及图片的版权归各自权利人所有，转载须注明来源并遵守相应授权。

部署和使用本程序须遵守本免责声明，以及部署服务器所在地及所属国家、使用者所在国家或地区的适用法律法规。程序作者对使用者的任何不当行为及其后果不承担责任。
