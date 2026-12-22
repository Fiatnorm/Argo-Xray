# Argo-Xray · AGX v2026.12.22.01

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

复制 [配置示例](argo-xray.env.example)，填写 `ARGO_DOMAIN` 和 `ARGO_TOKEN`，将文件权限设为 `600`。首次安装时删除示例中的 `UUID` 行即可自动生成 UUID。已安装实例可以只导入要修改的字段。

```bash
bash argo-xray.sh -i -f /path/to/argo-xray.env
agx -f /path/to/argo-xray.env
```

### 常用命令

运行 `agx` 打开控制中心。命令和单字母选项支持大小写，例如 `AGX -X`。

| 命令 | 用途 |
| --- | --- |
| `agx -n` / `agx -c` | 获取节点与订阅 / 管理配置、节点和 WARP |
| `agx -a` / `agx -x` | 管理服务 / 运行诊断 |
| `agx -t` / `agx -k` | 查看或重置流量统计 / 备份或恢复节点 |
| `agx -v` / `agx -i` | 更新组件 / 打开安装菜单 |
| `agx -l` / `agx -b` / `agx -u` | 切换语言 / 打开系统工具 / 卸载项目 |

## 节点与订阅

- **管理节点**：在 `agx -c` 中添加、修改或删除节点，保存后同步更新订阅。节点可沿用全局直连，也可单独指定 IPv4 / IPv6 直连、HTTP CONNECT（仅 TCP）或 SOCKS5。
- **导入客户端**：客户端收到订阅名称 `Argo-Xray` 和 24 小时更新间隔。从 `agx -n` 复制对应客户端的订阅地址，粘贴到客户端的订阅导入页面。也可以打开订阅面板，在 Status 页检查订阅是否可访问。
- **选择传输**：VLESS XHTTP 使用 `packet-up`，可通过原始链接、Base64 或支持 XHTTP 的 Mihomo 客户端导入。Sing-box 订阅包含四种 WebSocket 节点。

节点与路由改动优先通过 Xray API 热更新。涉及核心静态设置或热更新失败时会重启 Xray，原核心连接会断开。

## 直连与 WARP

直连默认优先使用 IPv4，仅有 IPv6 路由时使用 IPv6。在「配置中心 → WARP 分流」按域名或 geosite 配置 WARP。命中规则时走 WARP，其余流量使用节点指定出站，未指定时使用全局直连。

启用 WARP 时可选 warp-IPv4（默认）或 warp-IPv6。节点默认继承全局规则，也可单独设置域名、geosite 和出口。域名输入 `All` 匹配全部目标，输入 `None` 取消全匹配。独立规则为空时该节点不走 WARP，选择「恢复全局设置」可重新继承。

## 流量统计与备份

`agx -t` 可查看累计上传、下载及各入站和出站的流量，服务重启后保留历史。`agx -k` 用于导出或恢复节点列表。完整迁移时请另行保存 `config/argo-xray.env`、`config/language` 和 `data/traffic.db`。单节点 WARP 规则随环境配置保存。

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

- 感谢 [GeoJS](https://www.geojs.io/) 提供公网 IP 和地理信息查询。
- 感谢 [Abacus](https://v2.jasoncameron.dev/abacus/) 提供脚本执行计数 API。
- 感谢 [ArgoX](https://github.com/fscarmen/ArgoX) 和 [sba](https://github.com/fscarmen/sba) 提供实现参考。

## 免责声明

本程序仅供非营利的学习和了解。请于下载后 24 小时内删除，勿作任何商业用途。代码授权以仓库中的 [GPLv3](LICENSE) 为准。相关文字、数据及图片的版权归各自权利人所有，转载须注明来源并遵守相应授权。

部署和使用本程序须遵守本免责声明，以及部署服务器所在地及所属国家、使用者所在国家或地区的适用法律法规。程序作者对使用者的任何不当行为及其后果不承担责任。
