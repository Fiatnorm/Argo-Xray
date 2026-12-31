#!/usr/bin/env bash
set -Eeuo pipefail

VERSION="2026.12.31.01"
PROJECT_NAME="Argo-Xray"
PROJECT_CODE="AGX"
COMMAND_NAME="agx"
COMMAND_NAME_UPPER="AGX"
PROJECT_RELEASE_URL="https://raw.githubusercontent.com/Fiatnorm/Argo-Xray/main"
SCRIPT_STATS_URL="https://abacus.jasoncameron.dev"
SCRIPT_STATS_NAMESPACE="agx"
SCRIPT_STATS_KEY="fiatnorm"
SCRIPT_RUNS_TOTAL=""
SCRIPT_RUNS_REQUESTED=0
SCRIPT_RUNS_SHOWN=0
WORK_DIR="/etc/argo-xray"
CONFIG_DIR="${WORK_DIR}/config"
DATA_DIR="${WORK_DIR}/data"
SUBSCRIPTION_DIR="${WORK_DIR}/subscriptions"
ENV_FILE="${CONFIG_DIR}/argo-xray.env"
PEER_ENV_FILE="/etc/argo-singbox/config/argo-singbox.env"
XRAY_CONFIG="${CONFIG_DIR}/xray.json"
NGINX_CONFIG="/etc/nginx/conf.d/argo-xray.conf"
NODES_FILE="${DATA_DIR}/nodes.txt"
LOCAL_SCRIPT="${WORK_DIR}/argo-xray.sh"
BIN_DIR="${WORK_DIR}/bin"
BACKUP_DIR="${WORK_DIR}/backup"
MANAGED_FILE="${WORK_DIR}/managed"
NODES_CONFIG="${CONFIG_DIR}/nodes.conf"
TRAFFIC_DB="${DATA_DIR}/traffic.db"
TRAFFIC_ERROR_FILE="${DATA_DIR}/traffic.last_error"
SUB_FILE="${SUBSCRIPTION_DIR}/subscription.txt"
SUB_BASE64_FILE="${SUBSCRIPTION_DIR}/subscription.base64"
SUB_CLASH_FILE="${SUBSCRIPTION_DIR}/subscription.clash.yaml"
SUB_SING_BOX_FILE="${SUBSCRIPTION_DIR}/subscription.sing-box.json"
SUB_AUTO_QR_FILE="${SUBSCRIPTION_DIR}/subscription.auto.svg"
CORE_SERVICE="argo-xray-core"
ARGO_SERVICE="argo-xray-tunnel"
TRAFFIC_SERVICE="argo-xray-traffic"
TRAFFIC_TIMER="argo-xray-traffic"

DEFAULT_SERVER="jsdelivr.com"
DEFAULT_SERVER_PORT="443"
# 使用项目固定并校验的 Xray 正式稳定版。
DEFAULT_XRAY_VERSION="26.3.27"
DEFAULT_CLOUDFLARED_VERSION="2026.7.3"
SHADOWSOCKS_METHOD="chacha20-ietf-poly1305"

DEFAULT_ORIGIN_PORT=8080
readonly XRAY_STATS_PORT=18086
ORIGIN_PORT="$DEFAULT_ORIGIN_PORT"

UI_LANGUAGE="${UI_LANGUAGE:-zh}"
UI_WIDTH=64
UI_LABEL_WIDTH=18
if [[ -t 1 && ! -v NO_COLOR && "${TERM:-dumb}" != "dumb" ]]; then
  C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'; C_UNDERLINE=$'\033[4m'
  C_RED=$'\033[31m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
  C_BLUE=$'\033[34m'; C_MAGENTA=$'\033[35m'; C_CYAN=$'\033[36m'; C_WHITE=$'\033[37m'
  C_BRIGHT_RED=$'\033[91m'; C_BRIGHT_GREEN=$'\033[92m'; C_BRIGHT_YELLOW=$'\033[93m'
  C_BRIGHT_BLUE=$'\033[94m'; C_BRIGHT_MAGENTA=$'\033[95m'; C_BRIGHT_CYAN=$'\033[96m'
  C_BRIGHT_WHITE=$'\033[97m'
else
  C_RESET=""; C_BOLD=""; C_DIM=""; C_UNDERLINE=""; C_RED=""; C_GREEN=""; C_YELLOW=""
  C_BLUE=""; C_MAGENTA=""; C_CYAN=""; C_WHITE=""; C_BRIGHT_RED=""; C_BRIGHT_GREEN=""
  C_BRIGHT_YELLOW=""; C_BRIGHT_BLUE=""; C_BRIGHT_MAGENTA=""; C_BRIGHT_CYAN=""
  C_BRIGHT_WHITE=""
fi
# Embedded UI translations for standalone installation.
declare -A UI_EN
load_ui_dictionary() {
  [[ "${UI_DICTIONARY_READY:-0}" != 1 ]] || return 0
  UI_DICTIONARY_READY=1
  UI_EN=(
  ["启动"]="Start"
  ["安装已完成, 但服务检查未全部通过; 请修复后再使用节点."]="Installation finished with failed checks. Resolve these before using nodes."
  ["缺少配置事务快照."]="Configuration snapshot missing."
  ["请输入 0、1 或 2。"]="Enter 0, 1 or 2."
  ["请输入 0, 1, 2 或 3"]="Enter 0, 1, 2 or 3"
  ["请输入 0 到 12"]="Enter a number from 0 to 11"
  ["监听端口已被其他节点使用，请重新输入。"]="The port is already used by another node. Try again."
  ["配置文件路径"]="Configuration file path"
  ["出站"]="Outbound"
  ["修改配置"]="Edit configuration"
  ["服务重启"]="Restart services"
  ["输入 REMOVE 确认卸载"]="Type REMOVE to confirm uninstallation"

  ['客户端指纹']='Client fingerprint'
  ['当前指纹']='Current fingerprint'
  ['指纹选择']='Fingerprint selection'
  ['客户端指纹无效.']='Invalid client fingerprint.'
  ['WARP 出口']='WARP egress'
  ['请选择 [跟随全局]: ']='Select [Global]: '
  ['请选择 [独立设置]: ']='Select [Custom]: '
  ['请选择 [关闭]: ']='Select [Off]: '
  ['手动修改后重新应用']='Reapply manual edits'
  ['无法写入节点配置.']='Could not write the node configuration.'
  ['配置验证失败 · 正在恢复运行文件']='Apply failed. Restoring runtime files'
  ['配置文件含 NUL 字节.']='Configuration contains a NUL byte.'
  ['节点配置含控制字符.']='Control characters in node record.'
  ['跟随全局']='Global'
  ['独立设置']='Custom'
  ['关闭']='Off'
  ['WARP 分流']='WARP routing'
  ['All 匹配全部目标, None 清空当前项.']='All matches all targets. None clears this field.'
  ['节点配置需要九个字段.']='Expected nine node fields.'
  ['WARP 末三项必须留空.']='Leave the last three WARP fields empty.'
  ['WARP 模式无效.']='Invalid WARP mode.'
  ['WARP 域名或分类无效.']='Invalid WARP domains or categories.'
  ['配置未生效 · 已恢复运行文件, 请检查手动修改.']='Apply failed. Runtime files restored. Check your edits.'
  ['WARP 状态']='WARP status'
  ['WARP 配置']='WARP configuration'
  ['未检测到可用路由']='No usable route detected'
  ['WARP 出口 [warp-IPv4 / warp-IPv6; 默认 warp-IPv4]: ']='WARP egress [warp-IPv4 / warp-IPv6; default warp-IPv4]: '
  ['WARP 出口 [warp-IPv4 / warp-IPv6; 默认 warp-IPv6]: ']='WARP egress [warp-IPv4 / warp-IPv6; default warp-IPv6]: '
  ['使用全局设置']='Using global settings'
  ['节点 WARP 配置无效.']='Invalid node WARP configuration.'
  ['all 必须单独填写在域名规则中.']='Enter all by itself in the domain field.'
  ['Argo 回源端口']='Argo origin port'
  ['另一项目正在使用 WARP SOCKS5 端口 ']='The other project uses WARP SOCKS5 port '
  ['请使用该共享端口.']='Use that shared port.'
  ['检测到另一项目, 保留共享的 Nginx, WARP 和通用工具.']='The other project is installed. Keeping shared Nginx, WARP and utilities.'
  ['WARP 出口选项无效.']='Invalid WARP egress option.'
  ['出口选择']='Egress selection'
  ['证书验证']='Certificate verification'
  ['证书验证失败']='Certificate verification failed'
  ['TLS 证书验证失败']='TLS certificate verification failed'
  ['端口无效.']='The port is invalid.'
  ['上传']=Upload
  ['下载']=Download
  ['不可用']=Unavailable
  ['不存在']='does not exist'
  ['不支持的节点协议: ']='Unsupported node protocols:'
  ['与']=with
  ['与域名']='with domain name'
  ['为']=for
  ['仅打开节点备份与恢复菜单, 不接受文件路径参数.']='Only opens the node backup and recovery menu and does not accept file path parameters.'
  ['仅支持']='Only supports'
  ['代理']=agent
  ['代理端口不能与']='The proxy port cannot be used with'
  ['代理端口不能与流量统计']='Proxy port cannot be used with traffic statistics'
  ['代理端口冲突: ']='Proxy port conflict:'
  ['代理端口无效.']='The proxy port is invalid.'
  ['以']=to
  ['优选入口']='Preferred entry'
  ['优选入口格式不正确.']='The preferred entry format is incorrect.'
  ['优选入口端口无效']='The preferred entry port is invalid'
  ['优选入口端口无效.']='The preferred ingress port is invalid.'
  ['传输检查']='Transport checks'
  ['传输路径']='Transport path'
  ['传输路径格式错误: ']='The transmission path format is incorrect:'
  ['使用']=Use
  ['使用最新备份: ']='Use the latest backup:'
  ['修改节点']='Edit node'
  ['修改配置']='Modify configuration'
  ['停用']=Disable
  ['全局']='Global'
  ['全局流量']='Traffic total'
  ['公网']='Public network'
  ['公网出口']='Public egress'
  ['公网出口检测']='Public egress detection'
  ['内核管理脚本.']='Kernel management script.'
  ['内核配置']='Kernel configuration'
  ['写入']=write
  ['出口']=export
  ['出站']=Outbound
  ['出站地址族']='outbound address family'
  ['分流']=Routing
  ['分流规则']='Routing rules'
  ['分流?']='Diversion?'
  ['分类: ']=Category:
  ['创建备份']='Create backup'
  ['删除操作']='Delete operation'
  ['删除节点']='Delete node'
  ['到']=Arrive
  ['刷新统计']='Refresh traffic'
  ['功能特性']=Features
  ['协议']=Protocol
  ['占用']=occupy
  ['原因']=Reason
  ['原始节点']='Raw nodes'
  ['节点链接格式']='Node links'
  ['反代): ']='Anti-generation):'
  ['发行版代号, 不能安全配置']='Release codename, cannot be safely configured'
  ['取消']=Cancel
  ['可能修改']='may be modified'
  ['可能被其他网站使用']='other websites may use it'
  ['可选功能']=Optional
  ['合计']=Total
  ['后重试.']='Try again later.'
  ['启停']='Start and stop'
  ['启动标识']='Startup ID'
  ['启用']=Enable
  ['和']=and
  ['回源']=Origin
  ['回源端口']='Return-to-origin port'
  ['回源端口冲突']='Back-to-origin port conflict'
  ['回源端口冲突: ']='Return-to-origin port conflict:'
  ['回源端口无效']='The return-to-origin port is invalid'
  ['回源端口无效.']='The return-to-origin port is invalid.'
  ['回源端口相同.']='The return-to-origin port is the same.'
  ['固定隧道']='fixed tunnel'
  ['在线安装']='Online installation'
  ['在线安装会先获取并校验最新版本脚本, 再替换本地脚本.']='Online installation will first fetch and verify the latest script, then replace the local script.'
  ['域名']=Domain
  ['域名无效']='Invalid domain name'
  ['域名格式不正确.']='The domain name format is incorrect.'
  ['域名规则']='Domain rules'
  ['基础服务']='Basic services'
  ['备份不能直接保存到项目根目录.']='Backups cannot be saved directly to the project root directory.'
  ['备份位置']='Backup location'
  ['备份归档']='Backup archive'
  ['备份归档不包含可恢复的节点配置']='Backup archive does not contain recoverable node configuration'
  ['备份归档为空.']='The backup archive is empty.'
  ['备份归档创建失败.']='Backup archive creation failed.'
  ['备份归档包含符号链接或其他特殊文件, 拒绝恢复.']='The backup archive contains symbolic links or other special files, which refuses to be restored.'
  ['备份归档包含越界路径, 拒绝恢复.']='The backup archive contains an out-of-bounds path and is refused recovery.'
  ['备份恢复']='Backup / Restore'
  ['备份操作']='Backup operation'
  ['备份文件不存在: ']='The backup file does not exist:'
  ['备份文件夹必须使用绝对路径.']='The backup folder must use an absolute path.'
  ['备份文件必须以']='The backup file must end with'
  ['备份来源']='Backup source'
  ['备份目录中没有可恢复的归档: ']='There are no recoverable archives in the backup directory:'
  ['备份结构中缺少']='missing from backup structure'
  ['备份节点配置']='Backup node configuration'
  ['备份路径必须使用绝对路径.']='The backup path must use an absolute path.'
  ['备份配置']='Backup configuration'
  ['失败']=Failed
  ['安装']=Install
  ['安装.']=Installation.
  ['安装准备']='Installation preparation'
  ['安装失败; 当前发行版可能不受']='Installation failed; current distribution may not be supported'
  ['安装完成, 服务检查通过.']='The installation is complete and the service check passed.'
  ['安装已停止, 未覆盖现有服务.']='Installation stopped and existing services were not overwritten.'
  ['安装已完成, 但服务检查未全部通过; 请修复后再使用节点.']='The installation is complete, but all service checks did not pass; please repair before using the node.'
  ['安装方式']='Installation method'
  ['安装配置']='Installation configuration'
  ['官方']=official
  ['定时器已停止']='The timer has stopped'
  ['定时采集']='Regular collection'
  ['客户端, 注册与软件源?']='Client, registration and software source?'
  ['客户端.']=client.
  ['客户端切换到本地代理模式.']='The client switches to local proxy mode.'
  ['客户端安装完成.']='Client installation is complete.'
  ['客户端注册失败.']='Client registration failed.'
  ['客户端重新注册失败.']='Client re-registration failed.'
  ['客户端?']='Client?'
  ['将删除']='will be deleted'
  ['尚未安装.']='Not installed yet.'
  ['尚未采集']='No samples yet'
  ['工具']=Tools
  ['已停止']=Stopped
  ['已加载']=Loaded
  ['已取消']=Canceled
  ['已取消修改']='Changes cancelled'
  ['已取消卸载']='Uninstall canceled'
  ['已取消启动']='Startup canceled'
  ['已取消安装']='Installation canceled'
  ['已取消重置']='Reset canceled'
  ['已启动']=Started
  ['已启用']=Enabled
  ['已安装']=Installed
  ['已安装, 但找不到']='Installed but not found'
  ['已是目标版本.']='Already the target version.'
  ['已被其他节点使用']='Already used by other nodes'
  ['已被占用']='Already occupied'
  ['已通过']=Passed
  ['已配置']=Configured
  ['常用操作']='Common actions'
  ['并跳过全部代理路径的']='and skip all proxy paths'
  ['应用配置']='Applying configuration'
  ['开关']=Switch
  ['开头']=Beginning
  ['异常']=Error
  ['异常: 本地']='Exception: local'
  ['异常: 进程未运行']='Exception: Process is not running'
  ['当前']=current
  ['当前入口']='Current entrance'
  ['当前显示']='Currently showing'
  ['当前核心的统计计数读取失败, 未重置历史数据.']='Failed to read the statistics count of the current core and the historical data was not reset.'
  ['当前版本']='Current version'
  ['当前状态']='Current status'
  ['当前系统不支持']='The current system does not support'
  ['当前落地']='Current egress'
  ['当前规则']='Current rules'
  ['当前运行进程不是']='The currently running process is not'
  ['当前配置']='Current configuration'
  ['必填']=required
  ['保留']='keep'
  ['逗号分隔']='comma-separated'
  ['默认直连']='Direct by default'
  ['握手正常']='handshake OK'
  ['必须以']='Must be'
  ['恢复来源']='restore source'
  ['恢复节点配置']='Restore node configuration'
  ['恢复配置']='Restore config'
  ['或']=or
  ['执行']=Executed
  ['拒绝安装.']='Installation refused.'
  ['拒绝覆盖.']='Deny coverage.'
  ['指向']='point to'
  ['控制中心']='Control center'
  ['支持.']=Support.
  ['新的节点参数']='New node parameters'
  ['无']=None
  ['无效']=Invalid
  ['无效.']=Invalid.
  ['无效选项']='Invalid choice'
  ['无效选项: ']='Invalid choice: '
  ['无法初始化']='Unable to initialize'
  ['无法初始化流量数据库.']='Unable to initialize traffic database.'
  ['无法启动']='Unable to start'
  ['无法把']='Can'"'"'t put it'
  ['无法确定']='Unable to determine'
  ['无法自动安装: 当前系统没有']='Unable to install automatically: The current system does not have'
  ['无法识别']=Unrecognized
  ['无法识别系统, 仅支持']='Unable to recognize the system, only supports'
  ['无法读取']='Unable to read'
  ['无法读取备份归档目录.']='Unable to read backup archive directory.'
  ['无法通过']='Unable to pass'
  ['无法重置流量统计.']='Unable to reset traffic statistics.'
  ['旧']=old
  ['是']=yes
  ['暂不可读']='Not readable yet'
  ['更新']=update
  ['更新后验证失败, 正在自动回滚.']='Verification failed after update and is being automatically rolled back.'
  ['最新备份']='latest backup'
  ['最新安装脚本']='Latest installation script'
  ['最新版本']='Latest version'
  ['最近采集']='Recently collected'
  ['服务']=service
  ['服务操作']='Service actions'
  ['服务文件一致']='Service files are consistent'
  ['服务文件不存在']='Service file does not exist'
  ['服务文件未同步']='Service files are not synchronized'
  ['服务状态']='Service status'
  ['服务管理']=Services
  ['未变更']=unchanged
  ['未启用']=Disabled
  ['未安装']='Not installed'
  ['未找到']='not found'
  ['未提供']='Not provided'
  ['未清理旧']='Not cleaning old'
  ['未监听.']='Not listening.'
  ['未知']=Unknown
  ['未知安装参数: ']='Unknown installation parameters:'
  ['未知安装模式: ']='Unknown installation mode:'
  ['未确认']=Unconfirmed
  ['公网 IP 查询失败 · 未确认出口']='Public IP lookup failed · Egress unverified'
  ['公网 IP 查询失败 · 无法确认 IPv4/IPv6']='Public IP lookup failed · IPv4/IPv6 unverified'
  ['未运行']='Not running'
  ['未运行.']='Not running.'
  ['未运行或无法读取进程信息']='Not running or cannot read process information'
  ['未选择需要更新的组件.']='No components selected for update.'
  ['未通过']=failed
  ['未配置']='Not configured'
  ['本地']=local
  ['本地代理端口无效.']='The local proxy port is invalid.'
  ['本地安装']='Local installation'
  ['本地端口']='Local port'
  ['权限']=Permissions
  ['查询失败']='Query failed'
  ['标签']=Label
  ['校验失败.']='Verification failed.'
  ['核心']=core
  ['核心服务已重启']='Core services have been restarted'
  ['格式不正确.']='The format is incorrect.'
  ['检测到']=detected
  ['检测到未知命令链接']='Unknown command link detected'
  ['检测到现有']='Existing detected'
  ['检测到非本项目服务']='Non-project services detected'
  ['检测到非项目命令']='Non-project command detected'
  ['次']=times
  ['正在停止']=Stopping
  ['正在创建节点配置备份']='Creating node configuration backup'
  ['正在启动']=Starting
  ['正在安装']=Installing
  ['正在恢复节点配置']='Restoring node configuration'
  ['正在校验备份归档']='Verifying backup archive'
  ['正在获取最新安装脚本']='Getting the latest installation script'
  ['正在配置']=Configuring
  ['正在重启核心服务']='Restarting core services'
  ['正常']=Healthy
  ['每分钟']='per minute'
  ['没有']=None
  ['没有可用的后续节点端口.']='No subsequent node ports are available.'
  ['注册删除失败.']='Registration deletion failed.'
  ['注册, 已取消启用.']='Registration, deactivated.'
  ['注册?']='Register?'
  ['流量数据库正忙, 请稍后重试.']='The traffic database is busy, please try again later.'
  ['流量统计']=Traffic
  ['流量统计定时器']='Traffic timer'
  ['流量统计定时器未运行.']='The traffic statistics timer is not running.'
  ['流量统计定时器运行正常.']='The traffic statistics timer is running normally.'
  ['流量统计已重置']='Traffic statistics have been reset'
  ['流量统计采集']='Traffic statistics collection'
  ['流量采集']='Traffic collector'
  ['添加节点']='Add node'
  ['版本.']=version.
  ['状态']=Status
  ['状态报告']='Status report'
  ['用户运行此脚本.']='User runs this script.'
  ['用法: ']=Usage:
  ['的']=of
  ['监听端口']='listening port'
  ['目标']=target
  ['目标版本']='Target version'
  ['目标网址无效: ']='Invalid destination URL:'
  ['直连']='direct connection'
  ['直连出站']='Direct egress'
  ['确认']=Confirm
  ['确认停用']='Confirm deactivation'
  ['确认删除并重新注册旧']='Confirm deletion and re-register the old'
  ['确认删除节点']='Delete node'
  ['确认卸载: ']='Confirm uninstall:'
  ['确认同时卸载']='Confirm to uninstall at the same time'
  ['确认安装']='Confirm installation'
  ['确认更新']='Confirm update'
  ['确认重置全部历史流量?']='Are you sure to reset all historical traffic?'
  ['空']=empty
  ['端口']=Port
  ['端口不能与']='Port cannot be used with'
  ['端口冲突: ']='Port conflict:'
  ['端口相同.']='The ports are the same.'
  ['第三方']='third party'
  ['简体中文']='简体中文'
  ['管理命令']=Commands
  ['系统']=system
  ['系统工具']='System tools'
  ['系统环境']=System
  ['系统维护']=Maintenance
  ['系统缺少']='System is missing'
  ['累计值']='Cumulative value'
  ['组件已回滚到更新前版本, 请查看']='The component has been rolled back to the pre-update version, please check'
  ['组件更新']='Update components'
  ['组件版本']=Components
  ['结尾.']='The end.'
  ['统计']=statistics
  ['统计操作']='Traffic actions'
  ['统计状态']='Statistical status'
  ['统计起点']='statistical starting point'
  ['缺少']=Missing
  ['缺少配置事务快照.']='Configuration transaction snapshot is missing.'
  ['缺少项目所有权标记, 拒绝备份.']='Missing project ownership tag, backup rejected.'
  ['缺少项目所有权标记, 拒绝恢复节点配置.']='Missing project ownership tag, refusing to restore node configuration.'
  ['缺少项目所有权标记, 拒绝自动卸载; 请人工核对']='Project ownership tag is missing, automatic uninstallation is refused; please check manually'
  ['网络出站']=Egress
  ['自适应']=Adaptive
  ['自适应订阅']='adaptive subscription'
  ['节点']=node
  ['节点代理']='Node proxy'
  ['节点列表']='Node list'
  ['节点协议']=Protocol
  ['节点参数']='Node parameters'
  ['节点文件']='Node file'
  ['节点文件不存在, 请先安装.']='The node file does not exist, please install it first.'
  ['节点标签']=Label
  ['节点标签, 路径或端口重复.']='Duplicate node label, path, or port.'
  ['节点标签: ']='Node label:'
  ['添加域名']='Add domains'
  ['删除域名']='Delete a domain'
  ['添加分类']='Add categories'
  ['删除分类']='Delete a category'
  ['可能修改 Linux 内核, 网络参数或系统磁盘']='May modify the Linux kernel, network settings, or disks'
  ['回源或顺延后的节点端口会占用流量统计 API 端口 ']='Origin or node ports would use the statistics API port '
  ['回源或顺延后的节点端口会占用 WARP SOCKS5 端口 ']='Origin or node ports would use the WARP SOCKS5 port '
  ['WARP 代理端口不能占用 Argo 回源端口 ']='WARP cannot use the Argo origin port '
  ['WARP 代理端口不能占用流量统计 API 端口 ']='WARP cannot use the statistics API port '
  ['WARP 代理端口不能占用节点监听端口 ']='WARP cannot use the node listener port '
  ['配置文件绝对路径: ']='Absolute path to the config file: '
  ['配置文件必须使用绝对路径.']='Use an absolute path to the config file.'
  ['配置文件路径不能为空.']='A config file path is required.'
  ['节点概览']=Nodes
  ['节点端口与']='Node port and'
  ['节点端口与流量统计']='Node port and traffic statistics'
  ['节点端口仍被未知进程占用.为避免终止第三方服务, 安装已停止.']='The node port is still occupied by an unknown process. To avoid terminating third-party services, installation has been stopped.'
  ['节点端口错误: ']='Node port error:'
  ['节点管理']=Nodes
  ['节点落地']=Egress
  ['节点落地 IP']='Node egress IP'
  ['节点订阅']=Subscriptions
  ['节点配置']='Node config'
  ['节点配置不存在: ']='Node configuration does not exist:'
  ['节点配置为空: ']='Node configuration is empty:'
  ['节点配置备份完成: ']='Node configuration backup completed:'
  ['节点配置字段数量错误.']='The number of node configuration fields is wrong.'
  ['节点配置恢复失败, 已回滚到恢复前状态.']='The node configuration failed to be restored and has been rolled back to the state before restoration.'
  ['节点配置恢复完成: ']='Node configuration restoration is completed:'
  ['范围']=Scope
  ['菜单']=Menu
  ['被']=Be
  ['规则']=Rules
  ['规则操作']='Rule actions'
  ['订阅']=Subscription
  ['订阅中心']='Subscription Center'
  ['订阅链接']='Subscription link'
  ['订阅面板']='Subscription panel'
  ['设置']=Set
  ['诊断结果']='Diagnostic result'
  ['语法检查失败.']='Syntax check failed.'
  ['语言设置']=Language
  ['语言设置已保存']='Language preference saved'
  ['请使用']='Please use'
  ['请先执行安装']='Please install first'
  ['请执行项目安装更新依赖.']='Please execute the project to install and update dependencies.'
  ['请确认']='Please confirm'
  ['请输入']='Please enter'
  ['请选择: ']='Select: '
  ['路径']=Path
  ['路由分流']=Routing
  ['软件包卸载失败, 请手工检查.']='Uninstallation of the software package failed, please check manually.'
  ['软件源.']='Software source.'
  ['软件源不可用; 请检查系统版本和网络后重试.']='The software source is unavailable; please check the system version and network and try again.'
  ['软件源并安装']='Software source and installation'
  ['软件源签名密钥下载失败.']='Software source signing key download failed.'
  ['软件源签名密钥指纹校验失败.']='Software source signature key fingerprint verification failed.'
  ['轻量版仅支持使用']='The lightweight version only supports the use of'
  ['输入']=input
  ['运行中']=Running
  ['运行内存']=Memory
  ['运行检查']='Runtime checks'
  ['运行正常.']='is running normally.'
  ['运行状态']='Runtime status'
  ['运行观测']=Monitoring
  ['运行诊断']=Diagnostics
  ['返回']=Back
  ['进程内存不可读']='Process memory is not readable'
  ['退出']=Exit
  ['退出脚本']=Exit
  ['选择']=Choose
  ['选择节点']='Select node'
  ['选项无效']='Invalid choice'
  ['部分进程不可读']='Some processes are unreadable'
  ['部分通用工具卸载失败, 请手工检查.']='Uninstallation of some common tools failed, please check manually.'
  ['配置']=Config
  ['配置.']=configuration.
  ['配置中心']=Configuration
  ['配置导入']='Import config'
  ['与快照不符或快照不可读']='Snapshot differs or is unreadable'
  ['未能保存上次有效配置']='Could not save the configuration snapshot.'
  ['配置已生效']='Configuration has taken effect'
  ['配置文件超过']='Profile exceeds'
  ['配置无效.']='Invalid configuration.'
  ['配置未变更']='Configuration unchanged'
  ['配置未生效']='Configuration does not take effect'
  ['配置检查']='Configuration check'
  ['逗号分隔, + 添加, - 删除, 省略符号则添加.']='Separate with commas. Use + to add (default) or - to remove.'
  ['配置维护']='Config maintenance'
  ['重载配置']='Reload config'
  ['导入配置']='Import config'
  ['节点 WARP']='Node WARP'
  ['geosite 规则']='geosite rules'
  ['分流模式']='Routing mode'
  ['分流模式无效.']='Invalid routing mode.'
  ['跳过 WARP']='Bypass WARP'
  ['Global · 跟随全局']='Global · Use global rules'
  ['Custom · 独立设置']='Custom · Use node rules'
  ['Off    · 跳过 WARP']='Off    · Bypass WARP'
  ['节点标签不能为空.']='Node tag cannot be empty.'
  ['配置输入']='Configuration input'
  ['配置验证失败']='Configuration verification failed'
  ['重启后未运行.']='Not running after restarting.'
  ['重启服务']='Restart service'
  ['重启核心服务']='Restart core services'
  ['重启范围']='Restart scope'
  ['重置统计']='Reset traffic'
  ['错误']=Error
  ['需注意']='Need to pay attention'
  ['项目卸载']='Uninstall project'
  ['项目安装']='Install project'
  ['项目文件']='project files'
  ['项目服务']='Project services'
  ['项目未变更']='The project has not changed'
  ['项目目录内仅允许使用默认备份目录']='Only the default backup directory is allowed in the project directory'
  ['项目目录解析结果异常, 拒绝递归删除: ']='The project directory parsing result is abnormal and recursive deletion is refused:'
  ['项目管理']=Project
  ['项目配置']='Project configuration'
  ['项目配置与统计数据']='Project configuration and statistics'
  ['风险提示']='Risk warning'
  ['默认']=Default
  ['默认保留']='Keep by default'
  ['默认目录']='default directory'
  ['默认)']='default)'
  ['入站统计']='Inbound traffic'
  ['出站统计']='Outbound traffic'
  ['历史节点']='Archived nodes'
  ['暂无数据']='No data'
  ['暂不可读取']=Unavailable
  ['入站']=Inbound
  ['节点落地 IP 选项无效']='Invalid direct egress family'
  ['WARP 出口选项无效']='Invalid WARP egress family'
  ['指定节点地址族']='Select this node'"'"'s direct address family'
  ['恢复默认直连']='Restore default direct egress'
  ['当前落地 IP']='Current egress family'
  ['选择 direct 出站地址族']='Select direct egress family'
  ['自动选择 (优先 IPv4)']='Auto (prefer IPv4)'
  ['节点出站配置无效']='Invalid node outbound'
  ['节点出站格式无效']='Invalid outbound format'
  ['节点配置字段数量错误']='Invalid number of node fields'
  ['协议不受支持']='Unsupported protocol'
  ['至少需要一条 WARP 域名或 geosite 规则']='WARP needs at least one domain or geosite rule'
  ['无效的 geosite 分类']='Invalid geosite category'
  ['缺少 Xray geosite.dat, 请先运行 agx -v 更新组件']='Xray geosite.dat is missing. Run agx -v to update components'
  ['geosite 分类']='Geosite categories'
  ['添加规则']='Add rules'
  ['删除规则']='Remove rules'
  ['未找到规则']='Rule not found'
  ['WARP 代理端口与项目端口冲突']='The WARP port conflicts with a project port'
  ['无法把 WARP 客户端切换到本地代理模式']='Could not switch WARP to local proxy mode'
  ['已加载 geosite 规则, WARP SOCKS5 运行检查见上方']='Geosite rules loaded. See the WARP SOCKS5 check above'
  ['WARP: 服务或本地代理端口异常']='WARP service or local proxy port failed'
  ['WARP 本地 SOCKS5 端口']='WARP local SOCKS5 port'
  ['正在应用配置并重启服务']='Applying configuration and restarting services'
  ['无法创建配置事务快照']='Could not create a configuration snapshot'
  ['缺少配置事务快照']='Configuration snapshot missing'
  ['配置验证失败, 正在恢复']='Configuration validation failed. Restoring the snapshot'
  ['配置恢复失败, 快照位于']='Restore failed. Snapshot saved at'
  ['已恢复原配置, 服务未能恢复运行']='Configuration restored. Services failed to restart'
  ['配置未生效, 已恢复原配置']='Configuration rejected. Previous configuration restored'
  ['安装配置无效']='Invalid installation configuration'
  ['Xray 配置生成失败']='Could not generate the Xray configuration'
  ['订阅面板生成失败']='Could not generate the subscription panel'
  ['无法从 GitHub 获取通过 SHA256 校验的安装脚本']='Could not download a checksum-verified installer from GitHub'
  ['下载失败 (已尝试直连和 GitHub 反代)']='Download failed after direct and GitHub proxy attempts'
  ['仅支持 amd64 和 arm64 架构']='Only amd64 and arm64 architectures are supported'
  ['优选入口格式必须为 域名/IP:端口 (IPv6 使用 [地址]:端口)']='Use host:port or [IPv6]:port for the preferred endpoint'
  ['端口必须是 1 到 65535']='Port must be between 1 and 65535'
  ['回源端口过大, 无法分配五个默认节点端口']='The origin port leaves no room for five default node ports'
  ['统计 API 端口与回源/节点端口重叠']='The statistics port overlaps the origin or default node ports'
  ['无法检查流量统计监听端口']='Could not check the statistics listener'
  ['流量统计所需的本地端口已被占用, 请释放后重试']='The local statistics port is busy. Release it and retry'
  ['配置所需的本地端口已被占用']='The configuration needs an occupied local port'
  ['第三方系统脚本下载失败']='Could not download the third-party system script'
  ['Nginx 回源尚未提供当前订阅']='The Nginx origin is not serving the current subscription'
  ['等待系统 APT 操作完成']='Waiting for the system APT operation to finish'
  ['旧回源端口仍在监听']='The old origin port is still listening'
  ['新旧监听端口互相占用, 请先切换到不重叠的回源端口']='The old and new listeners need each other’s ports. Move the origin to a non-overlapping port first'
  ['流量统计 API 端口不能与 Argo 回源端口相同']='The statistics port conflicts with the Argo origin port'
  ['WARP 代理端口不能与流量统计 API 端口相同']='The WARP port conflicts with the statistics port'
  ['WARP 代理端口不能与 Argo 回源端口相同']='The WARP port conflicts with the Argo origin port'
  ['Argo 域名不能为空']='Argo hostname is required'
  ['当前核心的统计计数读取失败, 未重置历史数据']='Could not read core counters. The traffic history was preserved'
  ['流量账本正忙']='Traffic database is busy'
  ['无法初始化 SQLite 流量账本']='Could not initialize the SQLite traffic database'
  ['写入 SQLite 流量账本失败']='Could not write to the SQLite traffic database'
  ['Xray Stats API 暂不可读, 请检查核心配置']='Xray Stats API is unavailable. Check the core configuration'
  ['Xray Stats API 暂不可读 · 当前显示 SQLite 累计值']='Xray Stats API unavailable · showing SQLite totals'
  ['Stats API 返回了无法解析的计数数据']='Stats API returned invalid counters'
  ['Shadowsocks 原始订阅缺少 mux=0']='Raw Shadowsocks subscription is missing mux=0'
  ['Shadowsocks Clash 订阅缺少 mux=false']='Clash Shadowsocks subscription is missing mux=false'
  ['Shadowsocks Sing-box 订阅缺少 mux=0']='Sing-box Shadowsocks subscription is missing mux=0'
  ['人机挑战']=challenge
  ['XHTTP OPTIONS 和 TLS 检查通过']='XHTTP OPTIONS and TLS checks passed'
  ['公网传输探测超时']='Public transport probe timed out'
  ['公网传输探测失败']='Public transport probe failed'
  ['请释放该端口或更改回源端口']='Release the port or change the origin port'
  ['请先在配置中心启用并验证 WARP SOCKS5 代理']='Enable and verify the WARP SOCKS5 proxy in Settings first'
  ['配置文件必须是可读的普通文件']='The configuration file must be a readable regular file'
  ['文件没有可导入的配置项']='The file contains no importable settings'
  ['应用导入的全局参数']='Apply imported global settings'
  ['第 ']='Line '
  [' 行需要 KEY=value 格式']=' requires KEY=value'
  [' 行包含未知配置项']=' has an unknown setting'
  [' 行重复定义']=' redefines'
  [' 行的 ']=': invalid value for '
  ['端口已被其他节点使用']='Port is already used by another node'
  ['传输路径已被其他节点使用']='The path is already used by another node'
  ['节点标签已被其他节点使用']='Another node already uses this tag'
  ['节点标签已存在']='This node tag already exists'
  ['传输路径已存在']='This path already exists'
  ['监听端口已存在']='This listen port already exists'
  ['协议不受支持, 请重新输入']='Unsupported protocol. Try again'
  ['请重新输入']='Try again'
  ['字母/数字']=letters/digits
  ['以 / 开头']='starts with /'
  ['该端口由 Nginx 回源使用']='The port is used by the Nginx origin'
  ['该端口由流量统计 API 使用']='The port is used by the traffic API'
  ['节点已修改，但旧标签的历史统计未能迁移']='Node edited. Traffic history for the previous tag could not be migrated'
  ['至少必须保留一个节点']='Keep at least one node'
  ['请在 Cloudflare 将 Public Hostname 的 Service 改为']='Set the Public Hostname service in Cloudflare to'
  ['请确认 Public Hostname 指向']='Make sure the Public Hostname points to'
  ['并跳过全部代理路径的 Challenge/WAF']='and exclude all proxy routes from challenges or WAF rules'
  ['文件或目录']='file or directory'
  ['备份目录中没有可恢复的归档']='No restore archive found in the backup directory'
  ['节点配置备份完成']='Node backup created'
  ['节点配置恢复完成']='Node configuration restored'
  ['节点配置恢复失败, 已回滚到恢复前状态']='Node restore failed. Previous configuration restored'
  ['目录权限正确']='Directory permissions OK'
  ['目录权限异常']='Unexpected directory permissions'
  ['当前 ']='Current: '
  ['Argo Token 已配置且服务文件一致']='Argo Token matches the service file'
  ['Argo Token 缺失或服务文件未同步']='Argo Token missing or service file out of sync'
  ['WARP 目标可访问']='WARP can reach'
  ['WARP 目标无法通过本地代理访问']='WARP proxy could not reach'
  ['诊断发现异常, 请检查上方项目']='Diagnostics found problems. Review the failed checks above'
  ['存在提示']='Warnings found'
  ['警告']=warnings
  ['错误日志']='Error logs'
  ['运行正常']='Running normally'
  ['服务重启']='Restart services'
  ['操作范围']=Scope
  ['服务未就绪, 请运行 agx -x 检查']='Services are not ready. Run agx -x to diagnose'
  ['可能修改 Linux 内核, BBR 与系统磁盘']='May change the Linux kernel, BBR or system disk'
  ['确认启动第三方脚本']='Start the third-party script'
  ['确认同时卸载 curl 等通用工具']='Also uninstall curl and other shared tools'
  ['可能被其他程序使用']='other programs may use them'
  ['检测到 Argo-Singbox, 保留共享的 Nginx, WARP 和通用工具']='Argo-Singbox detected. Keeping shared Nginx, WARP and utilities'
  ['已彻底卸载; 本次脚本执行结束']='was uninstalled'
  ['可用参数']='Available options'
  ['用法']=Usage
  ['已更新']=updated
  ['安装已完成, 但服务检查未全部通过']='Installation completed with failed checks'
  ['服务尚未全部就绪, 正在检查启动状态']='Checking services that have yet to become ready'
  ['检测到现有 ']='Found existing '
  ['拒绝覆盖']='Refusing to overwrite'
  ['已停止遗留项目核心进程']='Stopped legacy core process'
  ['缺少项目所有权标记']='Missing project ownership marker'
  ['请释放后重试']='Release it and retry'
  ['服务检查通过']='Service checks passed'
  ['请修复后再使用节点']='Fix the reported problems before using nodes'
  ['备份文件夹必须使用绝对路径']='Use an absolute backup directory'
  ['备份不能直接保存到项目根目录']='Select a backup location outside the project root'
  ['备份路径必须使用绝对路径']='Use an absolute backup path'
  ['备份文件必须以 .tar.gz 结尾']='Backup must end in .tar.gz'
  ['备份归档创建失败']='Could not create the backup archive'
  ['无法读取备份归档目录']='Could not read archive members'
  ['备份归档为空']='Backup archive is empty'
  ['备份归档 gzip 校验失败']='Backup gzip check failed'
  ['备份结构中缺少 nodes.conf']='Archive is missing nodes.conf'
  ['输入 REMOVE 确认卸载']='Type REMOVE to confirm uninstallation'
  ['脚本统计']='Script runs'
  ['诊断完成']='Diagnostics complete'
  ['个错误']='errors'
  ['个提醒']='warnings'
  ['字段或节点无效']='Invalid settings or nodes'
  ['服务或端口异常']='Service or port unavailable'
  ['端口检测: 本地端口监听正常.']='Port check: All local ports are listening normally.'
  ['端口检测失败 · 未监听: ']='Port check failed · Not listening: '
  ['IPv4 出口']='IPv4 egress'
  ['IPv6 出口']='IPv6 egress'
  ['Token 无效.']='Invalid token.'
  ['Argo 域名格式不正确.']='Invalid Argo hostname.'
  ['直连出口']='Direct egress'
  ['出口只能选择 IPv4 或 IPv6.']='Choose IPv4 or IPv6 for direct egress.'
  ['未能验证公网出口, 请检查网络后重试.']='Could not verify public egress. Check the network and retry.'
  ['请选择节点落地 IP: ']='Select the node egress IP: '
  ['节点已添加: ']='Node added: '
  ['节点已修改: ']='Node updated: '
  ['节点已删除: ']='Node deleted: '
  ['不可达']='unreachable'
  ['失败 ·']='Failed ·'
  ['客户端指纹选项无效.']='Invalid fingerprint option.'
  ['客户端指纹已更新']='Client fingerprint updated'
  ['WARP 出口已更新']='WARP egress updated'
  ['当前出口']='Current egress'
  ['不能删除最后一个']='Cannot delete the last one'
  ['全局统计']='Total traffic'
  ['内核, 网络参数或系统磁盘']='Kernel, network parameters or system disk'
  ['分流.']=Diversion.
  ['分流已停用']='Diversion is disabled'
  ['分类.']=classification.
  ['分类不能为空.']='A category is required.'
  ['启动第三方系统脚本']='Start third-party system scripts'
  ['回源占用']='origin'
  ['回源地址']='Origin address'
  ['回源已更新: ']='origin updated: '
  ['域名.']='domain name.'
  ['域名: ']='Domain name:'
  ['已卸载']=Uninstalled
  ['已取消删除']='Deletion canceled'
  ['已恢复修改前配置']='Configuration before modification has been restored'
  ['已更新: ']=Updated:
  ['当前没有']='No current '
  ['Direct · 恢复直连']='Direct · Restore direct connection'
  ['或留空使用']='Or leave it blank to use'
  ['或输入']='or enter'
  ['新增分类']='Add new category'
  ['新增域名']='Add domain name'
  ['新增域名不能为空.']='The new domain name cannot be empty.'
  ['未找到节点: ']='Node not found:'
  ['本地端口冲突']='local port conflict'
  ['本地端口无效']='Invalid local port'
  ['核心服务重启']='Core service restart'
  ['格式检查未通过']='Format check failed'
  ['正在恢复修改前配置']='Restoring configuration before modification'
  ['流量统计已刷新.']='Traffic statistics refreshed.'
  ['目标.']=target.
  ['确认启动第三方系统脚本?']='Are you sure you want to start the third-party system script?'
  ['端口范围必须为']='Port range must be '
  ['第三方工具']='Third party tools'
  ['第三方脚本不属于']='Third-party script is unaffiliated with'
  ['系统未变更']='System unchanged'
  ['统计数据未变更']='Statistics unchanged'
  ['至少必须保留一个节点.']='At least one node must be retained.'
  ['节点代理无效']='Invalid node proxy'
  ['节点协议无效']='Node protocol is invalid'
  ['节点标签已存在: ']='Node label already exists:'
  ['要删除的分类: ']='Categories to be deleted:'
  ['要删除的域名: ']='Domain name to be deleted:'
  ['请先启用']='Please enable first'
  ['请同步确认']='Please confirm simultaneously'
  ['请输入有效域名']='Please enter a valid domain name'
  ['请输入标准']='Please enter criteria'
  ['路径冲突']='path conflict'
  ['路径无效']='Invalid path'
  ['节点标签无效 · 仅支持字母, 数字, 下划线和连字符']='Invalid node label · Use letters, digits, underscores, or hyphens'
  ['节点协议无效 · 仅支持 VLESS / VMess / Trojan / VLESS XHTTP / Shadowsocks']='Unsupported protocol · Use VLESS / VMess / Trojan / VLESS XHTTP / Shadowsocks'
  ['传输路径无效 · 必须以 / 开头, 且使用有效路径字符']='Invalid transport path · Start with / and use valid path characters'
  ['传输路径冲突 · ']='Transport path conflict · '
  ['被 Xray Stats API 占用']='is reserved by the Xray Stats API'
  ['Argo Tunnel 或 Xray Core 服务文件不存在 · 请先执行安装']='Argo Tunnel or Xray Core service files are missing · Install the project first'
  ['流量统计刷新失败 · 请运行 ']='Traffic refresh failed · Run '
  ['节点已修改, 但旧标签的历史统计未能迁移.']='Node updated, but traffic history could not be moved to the new label.'
  ['未找到域名: ']='Domain not found: '
  ['未找到分类: ']='Category not found: '
  ['域名不能为空.']='A domain is required.'
  ['请同步确认 Cloudflare Public Hostname Service 为 ']='Confirm the Cloudflare Public Hostname Service is set to '
  ['请先启用 WARP 分流.']='Enable WARP routing first.'
  ['当前没有 WARP 域名.']='There are no WARP domains.'
  ['当前没有 geosite 分类.']='There are no geosite categories.'
  ['不能删除最后一个 WARP 目标.']='Cannot remove the last WARP target.'
  ['每次只能删除一个域名.']='Delete one domain at a time.'
  ['每次只能删除一个分类.']='Delete one category at a time.'
  ['WARP 分流已停用']='WARP routing disabled'
  ['请选择 [默认]: ']='Select [default]: '
  ['新增域名 [逗号分隔]: ']='Add domains [comma-separated]: '
  ['新增分类 [逗号分隔: google,openai]: ']='Add categories [comma-separated: google,openai]: '
  ['节点监听端口将从新回源端口之后依次分配.']='Node ports will be assigned consecutively after the new origin port.'
  ['配置未生效 · 已恢复修改前配置']='Configuration was not applied · Restored the previous configuration'
  ['无法更新节点监听端口.']='Could not update the node listener ports.'
  ['warp-svc 尚未就绪, 无法连接 WARP 本地控制接口.']='warp-svc is not ready · Cannot reach the local control socket.'
  ['配置导入已完成']='Configuration imported'
  ['WARP SOCKS5 未就绪.']='WARP SOCKS5 is not ready.'
  ['Xray 已热更新.']='Xray configuration updated live.'
  ['配置需要重启 Xray 核心.']='The configuration requires an Xray core restart.'
  ['无法打开配置锁.']='Could not open the configuration lock.'
  ['另一个配置操作正在运行.']='Another configuration operation is in progress.'
  ['无法确认本地 Xray 版本, 请先更新组件.']='Could not determine the installed Xray version. Update the component first.'
  ['简体中文(默认)']='简体中文 (default)'
  )
}
ui_text() {
  local rest="$*" output="" prefix part translated key candidate best_prefix best_key
  if [[ "${UI_LANGUAGE:-zh}" == zh || -z "$rest" ]]; then builtin printf '%s' "$rest"; return; fi
  load_ui_dictionary
  # Literal dictionary matches do not depend on platform-specific Chinese collation ranges.
  if [[ -n "${UI_EN[$rest]+present}" ]]; then builtin printf '%s' "${UI_EN[$rest]}"; return; fi
  while [[ -n "$rest" ]]; do
    best_key=""; best_prefix="$rest"
    for key in "${!UI_EN[@]}"; do
      [[ "$rest" == *"$key"* ]] || continue
      candidate="${rest%%"$key"*}"
      if [[ -z "$best_key" ]] || ((${#candidate} < ${#best_prefix})) ||
         { ((${#candidate} == ${#best_prefix})) && ((${#key} > ${#best_key})); }; then
        best_key="$key"; best_prefix="$candidate"
      fi
    done
    [[ -n "$best_key" ]] || { output+="$rest"; break; }
    prefix="$best_prefix"; part="$best_key"
    rest="${rest#"$prefix$part"}"; translated="${UI_EN[$part]}"
    [[ -z "$prefix" || "$prefix" != *[A-Za-z0-9] ]] || prefix+=" "
    [[ -z "$rest" || "$rest" != [A-Za-z0-9]* ]] || translated+=" "
    output+="${prefix}${translated}"
  done
  output="${output//：/: }"; output="${output//（/(}"; output="${output//）/)}"
  output="${output//；/; }"; output="${output//，/, }"; output="${output//。/.}"
  builtin printf '%s' "$output"
}
ui_printf() {
  local format
  format="$(ui_text "$1")"; shift
  builtin printf "$format" "$@"
}

ui_line() {
  local char="${1:--}"
  UI_LAST_WAS_LINE=1
  printf '%s%*s%s\n' "$C_BRIGHT_BLUE" "$UI_WIDTH" '' "$C_RESET" | tr ' ' "$char"
}
green() { printf '%s✓ %s%s\n' "$C_BRIGHT_GREEN" "$(ui_text "$*")" "$C_RESET"; }
yellow() { printf '%s! %s%s\n' "$C_BRIGHT_YELLOW" "$(ui_text "$*")" "$C_RESET"; }
red() {
  if [[ -t 2 && ! -v NO_COLOR && "${TERM:-dumb}" != "dumb" ]]; then
    printf '\033[91m✗ %s\033[0m\n' "$(ui_text "$*")" >&2
  else
    printf '✗ %s\n' "$(ui_text "$*")" >&2
  fi
}
info() { printf '%s• %s%s\n' "$C_BRIGHT_CYAN" "$(ui_text "$*")" "$C_RESET"; }
display_width() {
  local LC_ALL=C
  local text="$1" character code continuation remaining width=0
  while [[ -n "$text" ]]; do
    character="${text:0:1}"; text="${text:1}"
    printf -v code '%d' "'$character"
    remaining=0
    if ((code >= 0xc2 && code <= 0xdf)); then
      remaining=1; code=$((code & 0x1f))
    elif ((code >= 0xe0 && code <= 0xef)); then
      remaining=2; code=$((code & 0x0f))
    elif ((code >= 0xf0 && code <= 0xf4)); then
      remaining=3; code=$((code & 0x07))
    fi
    while ((remaining > 0)) && [[ -n "$text" ]]; do
      printf -v continuation '%d' "'${text:0:1}"
      ((continuation >= 0x80 && continuation <= 0xbf)) || break
      text="${text:1}"
      code=$(((code << 6) | (continuation & 0x3f)))
      remaining=$((remaining - 1))
    done
    if (( (code >= 0x0300 && code <= 0x036f) || (code >= 0xfe00 && code <= 0xfe0f) )); then
      continue
    elif (( (code >= 0x1100 && code <= 0x115f) || code == 0x2329 || code == 0x232a ||
      (code >= 0x2e80 && code <= 0xa4cf && code != 0x303f) ||
      (code >= 0xac00 && code <= 0xd7a3) || (code >= 0xf900 && code <= 0xfaff) ||
      (code >= 0xfe10 && code <= 0xfe19) || (code >= 0xfe30 && code <= 0xfe6f) ||
      (code >= 0xff00 && code <= 0xff60) || (code >= 0xffe0 && code <= 0xffe6) ||
      (code >= 0x1f300 && code <= 0x1faff) || (code >= 0x20000 && code <= 0x3fffd) )); then
      width=$((width + 2))
    else width=$((width + 1)); fi
  done
  printf '%s' "$width"
}
pad_right() {
  local text="$1" target="$2" width pad
  width="$(display_width "$text")"
  pad=$((target - width))
  ((pad < 0)) && pad=0
  printf '%s%*s' "$text" "$pad" ''
}
pad_left() {
  local text="$1" target="$2" width pad
  width="$(display_width "$text")"
  pad=$((target - width))
  ((pad < 0)) && pad=0
  printf '%*s%s' "$pad" '' "$text"
}

ui_page() {
  local title mode="${2:-none}" hint="" hint_text="" title_width hint_width padding default_text exit_text
  title="$(ui_text "$1")"
  [[ -z "${3:-}" ]] || title="${PROJECT_NAME} · $3 $title"
  case "$mode" in
    main|back) hint_text="退出" ;;
    cancel) hint_text="取消" ;;
    default) hint="Enter · 默认 | 0 · 退出" ;;
    none) ;;
    *) die "未知页面提示模式: ${mode}" ;;
  esac
  hint_text="$(ui_text "$hint_text")"; hint="$(ui_text "$hint")"
  default_text="$(ui_text 默认)"; exit_text="$(ui_text 退出)"
  [[ -z "$hint_text" ]] || hint="0 · ${hint_text}"
  printf '%s%s◆ %s%s' "$C_BOLD" "$C_BRIGHT_MAGENTA" "$title" "$C_RESET"
  if [[ -n "$hint" ]]; then
    title_width="$(display_width "◆ $title")"
    hint_width="$(display_width "$hint")"
    padding=$((UI_WIDTH - title_width - hint_width))
    if ((padding < 2)); then
      [[ -n "${3:-}" ]] || printf '\n'
      padding=2
    fi
    if [[ "$mode" == "default" ]]; then
      printf '%*s%sEnter%s · %s%s%s | %s0%s · %s%s%s\n' "$padding" '' \
        "$C_BRIGHT_YELLOW" "$C_RESET" "$C_BRIGHT_WHITE" "$default_text" "$C_RESET" \
        "$C_BRIGHT_YELLOW" "$C_RESET" "$C_BRIGHT_WHITE" "$exit_text" "$C_RESET"
    else
      printf '%*s%s0%s · %s%s\n' "$padding" '' "$C_BRIGHT_YELLOW" "$C_BRIGHT_WHITE" \
        "$hint_text" "$C_RESET"
    fi
  else
    printf '\n'
  fi
  ui_line
}
brand() { ui_page "$1" "${2:-none}" "${3:-}"; }
system_summary() {
  local os="Linux" arch kernel
  if [[ -r /etc/os-release ]]; then
    os="$(
      # shellcheck disable=SC1091
      source /etc/os-release
      printf '%s%s' "${NAME:-Linux}" "${VERSION_ID:+ ${VERSION_ID}}"
    )"
  fi
  case "$(uname -m)" in
    x86_64|amd64) arch="amd64" ;;
    aarch64|arm64) arch="arm64" ;;
    *) arch="$(uname -m)" ;;
  esac
  kernel="$(uname -r)"
  printf '%s · %s · Kernel %s' "$os" "$arch" "${kernel%%-*}"
}
ip_json_string() {
  if command -v jq >/dev/null 2>&1; then
    jq -rs --arg key "$2" 'select(length == 1) | .[0] | objects | .[$key] | strings' \
      <<<"$1" 2>/dev/null || true
  else
    # The install path can reach this before jq is available. Both APIs return flat objects.
    local json object_pattern='^[[:space:]]*\{.*\}[[:space:]]*$'
    json="$(tr '\n' ' ' <<<"$1")"
    [[ "$json" =~ $object_pattern ]] || return 0
    sed -n "s/.*\"$2\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" <<<"$json"
  fi
}
public_ip_from_json() {
  local family="$1" ip
  ip="$(ip_json_string "$2" ip)"
  case "$family" in
    4) valid_ipv4 "$ip" || return 1 ;;
    6) [[ "$ip" == *:* && "$ip" != :: && "$ip" != ::1 ]] &&
       valid_ipv6 "$ip" || return 1 ;;
    *) return 1 ;;
  esac
  printf '%s\n' "$ip"
}

public_ip_query() {
  local family="$1" route source destination=1.1.1.1 json url
  [[ "$family" == 4 || "$family" == 6 ]] || return 1
  [[ "$family" != 6 ]] || destination=2606:4700:4700::1111
  route="$(ip -"$family" route get "$destination" 2>/dev/null)" || return 1
  source="$(awk '{for(i=1;i<NF;i++) if($i=="src") {print $(i+1); exit}}' <<<"$route")"
  case "$family" in
    4) valid_ipv4 "$source" && [[ "$source" != 0.* && "$source" != 127.* && "$source" != 169.254.* ]] || return 1 ;;
    6) [[ "$source" == *:* && "$source" != :: && "$source" != ::1 && "${source,,}" != fe[89ab]* ]] || return 1 ;;
  esac
  for url in "$GEOJS_GEO_URL" "https://$family.ident.me/json"; do
    if json="$(curl -"$family"fsS --noproxy '*' --interface "$source" --connect-timeout 2 --max-time 3 \
      "$url" 2>/dev/null)" && public_ip_from_json "$family" "$json" >/dev/null; then
      printf '%s\n' "$json"
      return 0
    fi
  done
  # A usable route with no verified response is distinct from a missing route.
  return 0
}
detect_public_ips() {
  local stage ipv4_pid ipv6_pid
  [[ "${PUBLIC_IPS_DETECTED:-0}" == 1 ]] && return 0
  stage="$(mktemp -d)" || return 1
  public_ip_query 4 >"$stage/ipv4" & ipv4_pid=$!
  public_ip_query 6 >"$stage/ipv6" & ipv6_pid=$!
  PUBLIC_IPV4_ROUTE=1 PUBLIC_IPV6_ROUTE=1
  wait "$ipv4_pid" || PUBLIC_IPV4_ROUTE=0
  wait "$ipv6_pid" || PUBLIC_IPV6_ROUTE=0
  PUBLIC_IPV4_JSON="$(cat "$stage/ipv4")"
  PUBLIC_IPV6_JSON="$(cat "$stage/ipv6")"
  rm -rf "$stage"
  PUBLIC_IPV4="$(public_ip_from_json 4 "$PUBLIC_IPV4_JSON" || true)"
  PUBLIC_IPV6="$(public_ip_from_json 6 "$PUBLIC_IPV6_JSON" || true)"
  PUBLIC_IPS_DETECTED=1
}
GEOJS_GEO_URL="https://get.geojs.io/v1/ip/geo.json"
public_ip_details() {
  local family="$1" json ip country asn organization
  [[ "$family" == "4" || "$family" == "6" ]] || return 2
  if [[ "${PUBLIC_IPS_DETECTED:-0}" == 1 ]]; then
    if [[ "$family" == 4 ]]; then json="${PUBLIC_IPV4_JSON:-}"; else json="${PUBLIC_IPV6_JSON:-}"; fi
  else
    json="$(public_ip_query "$family")" || return 1
  fi
  json="$(tr '\n' ' ' <<<"$json")"
  [[ -n "$json" ]] || return 1
  if command -v jq >/dev/null 2>&1; then
    IFS='|' read -r ip country asn organization < <(jq -r '
      [.ip // "", .country_code // .cc // "", .asn // "", .organization_name // .organization // .aso // ""]
      | map(tostring) | join("|")' <<<"$json" 2>/dev/null) || return 1
  else
    ip="$(ip_json_string "$json" ip)"
    country="$(ip_json_string "$json" country_code)"
    [[ -n "$country" ]] || country="$(ip_json_string "$json" cc)"
    asn="$(sed -n 's/.*"asn"[[:space:]]*:[[:space:]]*\([0-9]*\).*/\1/p' <<<"$json" | head -n 1)"
    organization="$(ip_json_string "$json" organization_name)"
    [[ -n "$organization" ]] || organization="$(ip_json_string "$json" organization)"
    [[ -n "$organization" ]] || organization="$(ip_json_string "$json" aso)"
  fi
  if [[ "$family" == "4" ]]; then
    valid_ipv4 "$ip" || return 1
  else
    [[ "$ip" != :: && "$ip" != ::1 && "$ip" == *:* ]] && valid_ipv6 "$ip" || return 1
  fi
  organization="$(sed -E 's/^AS[0-9]+[[:space:]]+//' <<<"$organization")"
  [[ "$asn" =~ ^[0-9]+$ ]] && asn="AS${asn}"
  printf '%s|%s|%s|%s' "$ip" "${country:-未知}" "${asn:-未知}" "${organization:-未知}"
}
public_ip_missing() {
  local route="PUBLIC_IPV${1}_ROUTE"
  if [[ "${!route:-1}" == 0 ]]; then
    printf '未检测到可用路由'
  else
    printf '公网 IP 查询失败 · 未确认出口'
  fi
}

public_ipv4_details() { public_ip_details 4; }
public_ipv6_details() { public_ip_details 6; }
node_overview() {
  [[ -s "$NODES_CONFIG" ]] || { printf 'VLESS 0 · VMess 0 · Trojan 0 · XHTTP 0 · SS 0'; return; }
  awk -F'|' '
    {protocols[$2]++}
    END {
      printf "VLESS %d · VMess %d · Trojan %d · XHTTP %d · SS %d", protocols["vless"], protocols["vmess"], protocols["trojan"], protocols["vless-xhttp"], protocols["shadowsocks"]
    }
  ' "$NODES_CONFIG"
}

control_panel() {
  local UI_LABEL_WIDTH=12
  local project_label
  printf '%s%s' "$C_BOLD" "$C_BRIGHT_CYAN"
  cat <<'EOF'
    ___                     _  __
   /   |  _________  ____  | |/ /_________ ___  __
  / /| | / ___/ __ \/ __ \ |   // ___/ __ `/ / / /
 / ___ |/ /  / /_/ / /_/ //   |/ /  / /_/ / /_/ /
/_/  |_/_/   \__, /\____//_/|_/_/   \__,_/\__, /
            /____/                       /____/
EOF
  printf '%s\n' "$C_RESET"
  project_label="$(pad_right "$PROJECT_NAME" "$UI_LABEL_WIDTH")"
  printf '%s%s%s%s  %sv%s%s · Argo Tunnel · Xray Core\n' \
    "$C_BOLD" "$C_BRIGHT_MAGENTA" "$project_label" "$C_RESET" "$C_BRIGHT_YELLOW" "$VERSION" "$C_RESET"
  key_value "功能特性" "WS/TLS · XHTTP · WARP"
  key_value "系统环境" "$(system_summary)"
  show_script_runs
  ui_line
  UI_TIGHT_SECTION=1
}
service_status() {
  local service="$1"
  if ! systemctl list-unit-files "${service}.service" --no-legend 2>/dev/null |
    grep -q "^${service}.service"; then
    printf '未安装'
  elif systemctl is-active --quiet "$service"; then
    printf '已启用 · 运行中'
  elif systemctl is-enabled --quiet "$service" 2>/dev/null; then
    printf '已启用 · 异常: 进程未运行'
  else
    printf '未启用 · 已停止'
  fi
}
service_label() {
  case "$1" in
    nginx) printf 'Nginx' ;;
    "$CORE_SERVICE") printf 'Xray Core' ;;
    "$ARGO_SERVICE") printf 'Argo Tunnel' ;;
    *) printf '%s' "$1" ;;
  esac
}
warp_status() {
  if [[ "${WARP_ENABLED:-0}" != "1" ]]; then
    printf '未启用 · 可选功能'
  elif warp_proxy_listening; then
    printf '已启用 · 运行中 · 127.0.0.1:%s' "$WARP_PROXY_PORT"
  else
    printf '已启用 · 异常: 本地 SOCKS5 不可用'
  fi
}
component_version_value() {
  local core_version tunnel_version version_color
  core_version="$(local_xray_version 2>/dev/null || ui_printf '未安装')"; core_version="${core_version:-$(ui_text 未安装)}"
  tunnel_version="$(local_cloudflared_version 2>/dev/null || ui_printf '未安装')"; tunnel_version="${tunnel_version:-$(ui_text 未安装)}"
  field_label "组件版本"
  printf '%sXray ' "$C_BRIGHT_WHITE"
  version_color="$C_BRIGHT_WHITE"
  [[ "$core_version" != [0-9]* ]] || version_color="$C_BRIGHT_YELLOW"
  printf '%s%s%s · cloudflared ' "$version_color" "$core_version" "$C_BRIGHT_WHITE"
  version_color="$C_BRIGHT_WHITE"
  [[ "$tunnel_version" != [0-9]* ]] || version_color="$C_BRIGHT_YELLOW"
  printf '%s%s%s\n' "$version_color" "$tunnel_version" "$C_RESET"
}
ui_pause() {
  if [[ -t 0 && -t 1 && "${TERM:-dumb}" != dumb ]]; then
    sleep 0.06
  fi
}

ui_clear_screen() {
  if [[ -t 0 && -t 1 && ! -v NO_COLOR && "${TERM:-dumb}" != dumb ]]; then
    printf '\033[H\033[2J'
  fi
}

section() {
  if [[ "${UI_TIGHT_SECTION:-0}" == "1" || "${UI_LAST_WAS_LINE:-0}" == "1" ]]; then
    UI_TIGHT_SECTION=0
  else
    printf '\n'
  fi
  UI_LAST_WAS_LINE=0
  ui_pause
  printf '%s%s▸ %s%s\n' "$C_BOLD" "$C_BRIGHT_BLUE" "$(ui_text "$*")" "$C_RESET"
}
subsection() { section "$*"; }
field_label() {
  printf '%s' "$C_BRIGHT_CYAN"
  pad_right "$(ui_text "$1")" "$UI_LABEL_WIDTH"
  printf '%s  ' "$C_RESET"
}
field_text() { printf '%s%s%s\n' "$2" "$1" "$C_RESET"; }
key_value() {
  local value value_color="$C_BRIGHT_WHITE"
  value="$2"
  field_label "$1"
  case "$1" in
    运行内存) value_color="$C_BRIGHT_MAGENTA" ;;
    管理命令)
      printf '%s%s%s / %s%s%s\n' "$C_BRIGHT_MAGENTA" "$COMMAND_NAME" "$C_BRIGHT_WHITE" \
        "$C_BRIGHT_MAGENTA" "$COMMAND_NAME_UPPER" "$C_RESET"
      return ;;
  esac
  if [[ "$2" == /* ]]; then field_text "$2" "$value_color"
  else field_text "$(ui_text "$value")" "$value_color"; fi
}
ip_value() {
  field_label "$1"
  field_text "$(ui_text "$2")" "$C_BRIGHT_MAGENTA"
}
endpoint_value() {
  local label="$1" host="$2" port="$3" color="$C_BRIGHT_WHITE" display_host="$2"
  [[ "$host" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ || "$host" =~ ^[0-9A-Fa-f:]+$ ]] && color="$C_BRIGHT_MAGENTA"
  [[ "$host" == *:* && "$host" != \[*\] ]] && display_host="[${host}]"
  field_label "$label"
  printf '%s%s:%s%s\n' "$color" "$display_host" "$port" "$C_RESET"
}
state_value() {
  local color="$C_BRIGHT_YELLOW" value="$2"
  case "$2" in
    *异常*|*错误*|*无效*|不可用*|未运行*|失败*|*Error*|*Invalid*|*Unavailable*|*Failed*|*Not\ running*) color="$C_BRIGHT_RED" ;;
    已启用*|运行中*|已通过*|已配置*|Enabled*|Running*|Passed*|Configured*) color="$C_BRIGHT_GREEN" ;;
    未配置*|未启用*|已停止*|未安装*|需注意*) color="$C_BRIGHT_YELLOW" ;;
  esac
  if [[ "$1" == "节点概览" ]]; then
    color="$C_BRIGHT_MAGENTA"
  fi
  value="$(ui_text "$value")"
  field_label "$1"
  field_text "$value" "$color"
}
link_value() {
  field_label "$1"
  printf '%s%s%s%s\n' "$C_BRIGHT_WHITE" "$C_UNDERLINE" "$2" "$C_RESET"
}
prompt() { printf '%s%s› %s%s' "$C_BOLD" "$C_BRIGHT_MAGENTA" "$(ui_text "$*")" "$C_RESET"; }
read_prompt() {
  local _readline_prompt _readline_color _readline_status=0
  if [[ -t 0 && -t 1 && -t 2 && ! -v NO_COLOR && "${TERM:-dumb}" != dumb ]]; then
    if [[ "${READLINE_READY:-0}" != 1 ]]; then
      set -o emacs
      bind -m emacs-standard '"\C-a": beginning-of-line' '"\C-e": end-of-line' \
        '"\e[D": backward-char' '"\eOD": backward-char' \
        '"\e[C": forward-char' '"\eOC": forward-char' \
        '"\C-w": unix-word-rubout' '"\C-u": unix-line-discard' \
        '"\C-k": kill-line' '"\C-y": yank' '"\C-l": clear-screen'
      READLINE_READY=1
    fi
    _readline_prompt="$(prompt "$1")"
    [[ "$1" != 优选入口* ]] || _readline_prompt+="$C_BRIGHT_MAGENTA"
    # Readline must exclude each ANSI sequence from its cursor-width calculation.
    for _readline_color in "$C_BOLD" "$C_BRIGHT_MAGENTA" "$C_RESET"; do
      [[ -z "$_readline_color" ]] || _readline_prompt="${_readline_prompt//"$_readline_color"/$'\001'"$_readline_color"$'\002'}"
    done
    IFS= read -e -r -p "$_readline_prompt" "$2" || _readline_status=$?
    [[ "$1" != 优选入口* ]] || printf '%s' "$C_RESET"
  else
    prompt "$1"
    [[ "$1" != 优选入口* ]] || printf '%s' "$C_BRIGHT_MAGENTA"
    IFS= read -r "$2" || _readline_status=$?
    [[ "$1" != 优选入口* ]] || printf '%s' "$C_RESET"
  fi
  return "$_readline_status"
}
after_menu_selection() {
  # Redirected input has no terminal echo to end the prompt line.
  [[ -t 0 ]] || printf '\n'
  printf '\n'
  # The next section already has its leading blank line.
  UI_LAST_WAS_LINE=1
  UI_AFTER_INPUT=0
  ui_pause
}

read_choice() {
  read_prompt "$1" REPLY || exit 0
  REPLY="${REPLY%$'\r'}"
  [[ "$1" != "请选择: " || -n "$REPLY" ]] || REPLY=0
  [[ "$REPLY" != 0 ]] || exit 0
  if [[ "$REPLY" =~ ^[0-9]+$ && "$REPLY" != 0 ]]; then
    after_menu_selection
  fi
}
read_input() {
  read_prompt "$1" "$2" || exit 0
  printf -v "$2" '%s' "${!2%$'\r'}"
  [[ "${!2}" != 0 ]] || exit 0
  UI_AFTER_INPUT=1
}
is_confirmed() { [[ "${1:-}" =~ ^[Yy]$ ]]; }
menu_item() {
  printf '  %s%2s%s  %s' "$C_BRIGHT_YELLOW" "$1" "$C_RESET" "$C_BRIGHT_WHITE"
  pad_right "$(ui_text "$2")" 28
  printf '%s%s%s%s\n' "$C_RESET" "$C_BRIGHT_CYAN" "${3:+[$3]}" "$C_RESET"
}
menu_hint() {
  printf '  %s•%s %s%s%s\n' "$C_BRIGHT_CYAN" "$C_RESET" "$C_DIM" "$(ui_text "$*")" "$C_RESET"
}
menu_hint_link() {
  printf '  %s•%s %s%s%s %s%s%s%s\n' "$C_BRIGHT_CYAN" "$C_RESET" \
    "$C_DIM" "$1" "$C_RESET" "$C_BRIGHT_WHITE" "$C_UNDERLINE" "$2" "$C_RESET"
}
protocol_label() {
  case "$1" in
    vless) printf 'VLESS' ;;
    vmess) printf 'VMess' ;;
    trojan) printf 'Trojan' ;;
    vless-xhttp) printf 'XHTTP' ;;
    shadowsocks) printf 'SS' ;;
    *) printf '%s' "$1" ;;
  esac
}

node_type_label() {
  case "$1" in
    vless) printf 'VLESS+WS+TLS' ;;
    vmess) printf 'VMess+WS+TLS' ;;
    trojan) printf 'Trojan+WS+TLS' ;;
    vless-xhttp) printf 'VLESS+XHTTP+TLS' ;;
    shadowsocks) printf 'Shadowsocks+WS+TLS' ;;
    *) printf '%s' "$1" ;;
  esac
}
die() { red "$*"; exit 1; }

require_root() {
  local os_id
  [[ ${EUID} -eq 0 ]] || die "请使用 root 用户运行此脚本."
  command -v systemctl >/dev/null 2>&1 || die "当前系统不支持 systemd."
  [[ -r /etc/os-release ]] || die "无法识别系统, 仅支持 Debian/Ubuntu."
  os_id="$(
    # shellcheck disable=SC1091
    source /etc/os-release
    printf '%s' "${ID:-}"
  )"
  [[ "$os_id" == "debian" || "$os_id" == "ubuntu" ]] ||
    die "仅支持 Debian/Ubuntu + systemd."
}

load_env() {
  if [[ -f "$ENV_FILE" ]]; then
    load_config_file "$ENV_FILE" || return 1
  fi
  UUID="${UUID:-}"
  ARGO_DOMAIN="${ARGO_DOMAIN:-}"
  SERVER="${SERVER:-$DEFAULT_SERVER}"
  SERVER_PORT="${SERVER_PORT:-$DEFAULT_SERVER_PORT}"
  ARGO_TOKEN="${ARGO_TOKEN:-}"
  ORIGIN_PORT="${ORIGIN_PORT:-$DEFAULT_ORIGIN_PORT}"
  WARP_ENABLED="${WARP_ENABLED:-0}"
  WARP_PROXY_PORT="${WARP_PROXY_PORT:-40000}"
  WARP_DOMAINS="${WARP_DOMAINS:-}"
  WARP_GEOSITES="${WARP_GEOSITES:-}"
  WARP_IP_FAMILY="${WARP_IP_FAMILY:-ipv4}"
  OUTBOUND_IP_FAMILY="${OUTBOUND_IP_FAMILY:-auto}"
  CLIENT_FINGERPRINT="${CLIENT_FINGERPRINT:-chrome}"
}

ensure_project_layout() {
  install -d -m 700 "$CONFIG_DIR" "$DATA_DIR" || return 1
  install -d -m 755 "$SUBSCRIPTION_DIR"
}

save_env() (
  local temp
  ensure_project_layout || return 1
  umask 077
  temp="$(mktemp "${ENV_FILE}.tmp.XXXXXX")" || return 1
  trap 'rm -f -- "$temp"' EXIT
  {
    printf 'UUID=%q\n' "$UUID"
    printf 'ARGO_DOMAIN=%q\n' "$ARGO_DOMAIN"
    printf 'SERVER=%q\n' "$SERVER"
    printf 'SERVER_PORT=%q\n' "$SERVER_PORT"
    printf 'ARGO_TOKEN=%q\n' "$ARGO_TOKEN"
    printf 'ORIGIN_PORT=%q\n' "$ORIGIN_PORT"
    printf 'WARP_ENABLED=%q\n' "$WARP_ENABLED"
    printf 'WARP_PROXY_PORT=%q\n' "$WARP_PROXY_PORT"
    printf 'WARP_DOMAINS=%q\n' "$WARP_DOMAINS"
    printf 'WARP_GEOSITES=%q\n' "$WARP_GEOSITES"
    printf 'WARP_IP_FAMILY=%q\n' "$WARP_IP_FAMILY"
    printf 'OUTBOUND_IP_FAMILY=%q\n' "$OUTBOUND_IP_FAMILY"
    printf 'CLIENT_FINGERPRINT=%q\n' "$CLIENT_FINGERPRINT"
  } >"$temp" || return 1
  chmod 600 "$temp" || return 1
  mv -f "$temp" "$ENV_FILE"
)

valid_uuid() { [[ "${1,,}" =~ ^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$ ]]; }
valid_path() { [[ "$1" =~ ^/[A-Za-z0-9._~-]+$ ]]; }
valid_port() { [[ "$1" =~ ^0*[0-9]{1,5}$ ]] && ((10#$1 >= 1 && 10#$1 <= 65535)); }
valid_argo_token() { [[ "$1" =~ ^[A-Za-z0-9._~+/=-]+$ ]]; }
valid_domain() { [[ "$1" =~ ^([A-Za-z0-9-]+\.)*[A-Za-z0-9-]+$ ]]; }
validate_environment() {
  valid_uuid "$UUID" || die "UUID 格式不正确."
  valid_argo_token "$ARGO_TOKEN" || die "Argo Token 格式不正确."
  valid_domain "$ARGO_DOMAIN" || die "Argo 域名格式不正确."
  valid_endpoint_host "$SERVER" || die "优选入口格式不正确."
  valid_port "$SERVER_PORT" || die "优选入口端口无效."
  valid_port "$ORIGIN_PORT" || die "Argo 回源端口无效."
  [[ "$WARP_ENABLED" == 0 || "$WARP_ENABLED" == 1 ]] || die "WARP_ENABLED 必须为 0 或 1."
  [[ "$OUTBOUND_IP_FAMILY" =~ ^(auto|ipv4|ipv6)$ ]] || die "节点落地 IP 选项无效."
  [[ "$WARP_IP_FAMILY" =~ ^(ipv4|ipv6)$ ]] || die "WARP 出口选项无效."
  [[ "$CLIENT_FINGERPRINT" == chrome || "$CLIENT_FINGERPRINT" == firefox ]] || die "客户端指纹无效."
  ((XRAY_STATS_PORT != 10#$ORIGIN_PORT)) || die "流量统计 API 端口不能与 Argo 回源端口相同."
  normalize_warp_domains "$WARP_DOMAINS" >/dev/null || return 1
  normalize_warp_geosites "$WARP_GEOSITES" >/dev/null || return 1
  valid_port "$WARP_PROXY_PORT" || die "WARP 本地代理端口无效."
  if [[ "$WARP_ENABLED" == "1" ]]; then
    ((10#$WARP_PROXY_PORT != XRAY_STATS_PORT)) || die "WARP 代理端口不能与流量统计 API 端口相同."
    ((10#$WARP_PROXY_PORT != 10#$ORIGIN_PORT)) || die "WARP 代理端口不能与 Argo 回源端口相同."
    validate_shared_warp_port || return 1
  fi
}

normalize_warp_domains() {
  local item host output="" seen=","
  local -a items
  IFS=',' read -ra items <<<"$1"
  for item in "${items[@]}"; do
    item="${item//[[:space:]]/}"
    [[ -n "$item" ]] || continue
    host="${item#*://}"; host="${host%%/*}"; host="${host%%:*}"
    host="${host#.}"
    [[ "$host" =~ ^([A-Za-z0-9-]+\.)*[A-Za-z0-9-]+$ ]] ||
      die "WARP 目标网址无效: ${item}"
    host="${host,,}"
    [[ "$seen" == *",${host},"* ]] && continue
    output+="${output:+,}${host}"
    seen+="${host},"
  done
  printf '%s\n' "$output"
}


normalize_warp_geosites() {
  local item output="" seen=","
  local -a items
  IFS=',' read -ra items <<<"${1,,}"
  for item in "${items[@]}"; do
    item="${item//[[:space:]]/}"
    item="${item#geosite:}"
    [[ -n "$item" ]] || continue
    [[ "$item" =~ ^[a-z0-9][a-z0-9_-]*(@[a-z0-9_-]+)?$ ]] ||
      die "无效的 geosite 分类: ${item}"
    [[ "$seen" != *",${item},"* ]] || continue
    output+="${output:+,}${item}"
    seen+="${item},"
  done
  printf '%s\n' "$output"
}

# Short readers discard the remaining fields. Keep empty trailing columns.
read_node() {
  IFS='|' read -r "$@" _ || [[ -n "${!1}" ]]
}

normalize_node_warp_rule() {
  local family="${1,,}" domains="$2" geosites
  [[ "$family" == ipv4 || "$family" == ipv6 ]] || die "WARP 出口选项无效."
  [[ ",${domains,,}," != *,none,* && ",${3,,}," != *,none,* ]] || die "WARP 域名或分类无效."
  geosites="$(normalize_warp_geosites "$3")" || return 1
  if [[ "${domains,,}" == all && -z "$geosites" ]]; then
    printf 'custom|all||warp:%s\n' "$family"
    return 0
  fi
  domains="$(normalize_warp_domains "$domains")" || return 1
  [[ ",$domains," != *,all,* && ",$geosites," != *,all,* ]] ||
    die "all 必须单独填写在域名规则中."
  printf 'custom|%s|%s|warp:%s\n' "$domains" "$geosites" "$family"
}

warp_geosite_categories() {
  local tag mode sites categories="" global_sites="${WARP_GEOSITES:-}"
  [[ "$WARP_ENABLED" == 1 && -s "$NODES_CONFIG" ]] || return 0
  while read_node tag _ _ _ _ mode _ sites _; do
    case "$mode" in
      global) categories+=",$global_sites"; global_sites="" ;;
      custom) categories+=",$sites" ;;
    esac
  done <"$NODES_CONFIG"
  normalize_warp_geosites "$categories"
}


valid_ipv4() {
  local octet
  local -a octets
  [[ "$1" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] || return 1
  IFS='.' read -ra octets <<<"$1"
  for octet in "${octets[@]}"; do
    ((10#$octet <= 255)) || return 1
  done
}

valid_ipv6() {
  [[ "$1" == *:* && "$1" =~ ^[0-9a-fA-F:.]+$ ]] &&
    getent ahostsv6 "$1" >/dev/null 2>&1 && return 0
  # getent ahostsv6 is filtered by AI_ADDRCONFIG, including on IPv4-only VPSs.
  [[ "$1" =~ ^[0-9a-fA-F:]+$ ]] || return 1
  local left="${1%%::*}" right="" part
  local -a groups
  [[ "$1" != *::* ]] || right="${1#*::}"
  [[ "$right" != *::* && "$left" != :* && "$left" != *: && "$right" != :* && "$right" != *: ]] || return 1
  IFS=':' read -ra groups <<<"${left}${left:+${right:+:}}${right}"
  for part in "${groups[@]}"; do [[ "$part" =~ ^[0-9a-fA-F]{1,4}$ ]] || return 1; done
  if [[ "$1" == *::* ]]; then ((${#groups[@]} < 8)); else ((${#groups[@]} == 8)); fi
}

valid_endpoint_host() {
  if [[ "$1" == *:* ]]; then valid_ipv6 "$1"
  elif [[ "$1" =~ ^[0-9.]+$ ]]; then valid_ipv4 "$1"
  else valid_domain "$1"; fi
}

parse_node_proxy() {
  local type=socks host port username password authority credentials
  case "$1" in
    http://*|socks5://*)
      [[ "$1" != http://* ]] || type=http
      authority="${1#*://}"
      authority="${authority%/}"
      [[ "$authority" == *@* && "${authority%@*}" != *@* ]] || return 1
      credentials="${authority%@*}"; authority="${authority##*@}"
      [[ "$credentials" == *:* ]] || return 1
      username="${credentials%%:*}"; password="${credentials#*:}"
      if [[ "$authority" == \[* ]]; then
        [[ "$authority" =~ ^\[([0-9A-Fa-f:]+)\]:([0-9]+)$ ]] || return 1
        host="${BASH_REMATCH[1]}"; port="${BASH_REMATCH[2]}"
      else
        [[ "$authority" =~ ^([^:]+):([0-9]+)$ ]] || return 1
        host="${BASH_REMATCH[1]}"; port="${BASH_REMATCH[2]}"
      fi
      ;;
    *) return 1 ;;
  esac
  valid_endpoint_host "$host" && valid_port "$port" || return 1
  [[ "$username" =~ ^[A-Za-z0-9._~-]+$ && "$password" =~ ^[A-Za-z0-9._~-]+$ ]] || return 1
  printf '%s|%s|%s|%s|%s\n' "$type" "$host" "$((10#$port))" "$username" "$password"
}

valid_node_outbound() {
  case "$1" in ""|direct|direct:ipv4|direct:ipv6) return 0 ;; esac
  parse_node_proxy "$1" >/dev/null
}

node_outbound_value() {
  local type host port unused family
  case "$1" in
    ""|direct|direct:ipv4|direct:ipv6)
      family="${1#direct:}"; [[ "$family" != direct ]] || family=""; family="${family:-$OUTBOUND_IP_FAMILY}"
      [[ "$family" != auto ]] || family=ipv4
      case "$family" in
        ipv4) printf 'Direct · %s' "${PUBLIC_IPV4:-${PUBLIC_IPV6:-IPv4}}" ;;
        ipv6) printf 'Direct · %s' "${PUBLIC_IPV6:-${PUBLIC_IPV4:-IPv6}}" ;;
      esac
      return
      ;;
  esac
  IFS='|' read -r type host port unused <<<"$(parse_node_proxy "$1")"
  [[ "$host" != *:* ]] || host="[$host]"
  if [[ "$type" == http ]]; then printf 'HTTP · %s:%s (TCP only)' "$host" "$port"
  else printf 'SOCKS5 · %s:%s' "$host" "$port"; fi
}

select_node_egress() {
  local current="$1" choice default=4
  detect_public_ips
  [[ "$current" == direct:ipv6 || ( -z "$PUBLIC_IPV4" && -n "$PUBLIC_IPV6" ) ]] && default=6
  [[ -n "$PUBLIC_IPV4" || -n "$PUBLIC_IPV6" ]] || die "未能验证公网出口, 请检查网络后重试."
  menu_hint "$(pad_right "$(ui_text 'IPv4 出口')" "$UI_LABEL_WIDTH")  ${PUBLIC_IPV4:-没有}"
  menu_hint "$(pad_right "$(ui_text 'IPv6 出口')" "$UI_LABEL_WIDTH")  ${PUBLIC_IPV6:-没有}"
  if [[ -n "$PUBLIC_IPV4" && -n "$PUBLIC_IPV6" ]]; then
    read_input "直连出口 [IPv4 / IPv6; 默认 IPv${default}]: " choice
    case "${choice,,}" in
      "") choice="$default" ;;
      ipv4|4) choice=4 ;;
      ipv6|6) choice=6 ;;
      *) die "出口只能选择 IPv4 或 IPv6." ;;
    esac
  elif [[ -n "$PUBLIC_IPV4" ]]; then choice=4
  else choice=6; fi
  NODE_EGRESS="direct:ipv${choice}"
}

node_outbound_hints() {
  menu_hint '[HTTP] http://user:pass@host:port'
  menu_hint '[SOCKS5] socks5://user:pass@host:port'
  [[ "${1:-}" != edit ]] || menu_hint "Direct · 恢复直连"
}

direct_outbound_fields() {
  local strategy=UseIPv4v6
  [[ "$1" != ipv6 ]] || strategy=UseIPv6v4
  printf ',"streamSettings":{"sockopt":{"domainStrategy":"%s"}}' "$strategy"
}

ensure_nodes_config() {
  [[ -f "$NODES_CONFIG" ]] && return
  local origin
  valid_port "$ORIGIN_PORT" || die "Argo 回源端口无效."
  origin=$((10#$ORIGIN_PORT))
  ((origin <= 65530)) || die "回源端口过大, 无法分配五个默认节点端口."
  (umask 077; cat >"$NODES_CONFIG" <<EOF
AGX-Vl|vless|/agx-vl|$((origin + 1))||global|||
AGX-Vm|vmess|/agx-vm|$((origin + 2))||global|||
AGX-Tr|trojan|/agx-tr|$((origin + 3))||global|||
AGX-Xh|vless-xhttp|/agx-xh|$((origin + 4))||global|||
AGX-Sh|shadowsocks|/agx-sh|$((origin + 5))||global|||
EOF
  ) || return 1
  chmod 600 "$NODES_CONFIG"
}

next_node_port() {
  local highest="$ORIGIN_PORT" port
  while IFS='|' read -r _ _ _ port _; do
    valid_port "$port" && ((10#$port > 10#$highest)) && highest="$port"
  done <"$NODES_CONFIG"
  ((10#$highest < 65535)) || die "没有可用的后续节点端口."
  printf '%s\n' "$((10#$highest + 1))"
}

validate_nodes_config() {
  local line tag protocol path port socks seen_tags="|" seen_paths="|" seen_ports="|"
  local row=0 mode domains sites family fields normalized
  [[ -f "$NODES_CONFIG" && ! -L "$NODES_CONFIG" && -s "$NODES_CONFIG" ]] || die "节点配置为空: ${NODES_CONFIG}"
  if IFS= read -r -d '' line <"$NODES_CONFIG"; then die "nodes.conf · 节点配置含控制字符."; fi
  while IFS= read -r line || [[ -n "$line" ]]; do
    ((row+=1))
    fields="${line//[!|]/}"
    [[ ${#fields} == 8 ]] || die "nodes.conf:$row · 节点配置需要九个字段."
    [[ "$line" != *[[:cntrl:]]* ]] || die "nodes.conf:$row · 节点配置含控制字符."
    read_node tag protocol path port socks mode domains sites family <<<"$line"
    case "$mode" in
      global|off) [[ -z "$family$domains$sites" ]] || die "nodes.conf:$row · WARP 末三项必须留空." ;;
      custom)
        [[ "$family" == warp:ipv4 || "$family" == warp:ipv6 ]] ||
          die "nodes.conf:$row · WARP 出口选项无效."
        normalized="$(normalize_node_warp_rule "${family#warp:}" "$domains" "$sites")" &&
          [[ "$normalized" == "$mode|$domains|$sites|$family" ]] ||
          die "nodes.conf:$row · WARP 域名或分类无效."
        ;;
      *) die "nodes.conf:$row · WARP 模式无效." ;;
    esac
    [[ "$tag" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]] || die "nodes.conf:$row · 节点标签格式错误: ${tag}"
    [[ "$protocol" =~ ^(vless|vmess|trojan|vless-xhttp|shadowsocks)$ ]] || die "nodes.conf:$row · 不支持的节点协议: ${protocol}"
    valid_path "$path" || die "nodes.conf:$row · 传输路径格式错误: ${path}"
    valid_port "$port" || die "nodes.conf:$row · 节点端口错误: ${port}"
    port=$((10#$port))
    ((port != 10#$ORIGIN_PORT)) || die "nodes.conf:$row · 节点端口与 Argo 回源端口冲突: ${port}"
    ((10#$port != XRAY_STATS_PORT)) || die "nodes.conf:$row · 节点端口与流量统计 API 端口冲突: ${port}"
    if [[ "${WARP_ENABLED:-0}" == 1 ]] && ((port == 10#$WARP_PROXY_PORT)); then
      die "nodes.conf:$row · 节点端口与 WARP 代理端口冲突: ${port}"
    fi
    [[ "$seen_tags" != *"|${tag}|"* && "$seen_paths" != *"|${path}|"* &&
      "$seen_ports" != *"|${port}|"* ]] || die "nodes.conf:$row · 节点标签, 路径或端口重复."
    seen_tags+="${tag}|"; seen_paths+="${path}|"; seen_ports+="${port}|"
    valid_node_outbound "$socks" || die "nodes.conf:$row · 节点出站配置无效: ${tag}"
  done <"$NODES_CONFIG"
}

detect_arch() {
  case "$(uname -m)" in
    x86_64|amd64) ARCH="amd64"; XRAY_ARCH="64" ;;
    aarch64|arm64) ARCH="arm64"; XRAY_ARCH="arm64-v8a" ;;
    *) die "仅支持 amd64 和 arm64 架构。" ;;
  esac
}

download() {
  local url="$1" output="$2"
  local candidate
  for candidate in "$url" \
    "https://github-proxy.fiatnorm.pp.ua/${url}" \
    "https://ghproxy.net/${url}" \
    "https://github.moeyy.xyz/${url}"; do
    if curl -fsSL --retry 3 --retry-all-errors --connect-timeout 10 --max-time 180 \
      "$candidate" -o "${output}.part"; then
      [[ -s "${output}.part" ]] || continue
      mv -f "${output}.part" "$output"
      return 0
    fi
    rm -f "${output}.part"
  done
  die "下载失败 (已尝试直连和 GitHub 反代): ${url}"
}

fetch_latest_installer() {
  local target="$1" checksum expected attempt
  checksum="$(mktemp)"
  for attempt in {1..3}; do
    if curl -fsSL --retry 2 --retry-all-errors --connect-timeout 10 --max-time 45 \
      "${PROJECT_RELEASE_URL}/argo-xray.sh.sha256" -o "$checksum" &&
      curl -fsSL --retry 2 --retry-all-errors --connect-timeout 10 --max-time 45 \
        "${PROJECT_RELEASE_URL}/argo-xray.sh" -o "$target"; then
      expected="$(awk '$2 == "argo-xray.sh" || $2 == "*argo-xray.sh" {print $1; exit}' "$checksum")"
      if [[ "$expected" =~ ^[a-fA-F0-9]{64}$ ]] &&
        printf '%s  %s\n' "$expected" "$target" | sha256sum -c - >/dev/null; then
        rm -f "$checksum"
        bash -n "$target" || die "最新安装脚本 Bash 语法检查失败."
        chmod 755 "$target"
        return 0
      fi
    fi
    yellow "GitHub 下载或校验失败 (${attempt}/3)."
  done
  rm -f "$checksum"
  die "无法从 GitHub 获取通过 SHA256 校验的安装脚本."
}

update_apt_indexes() (
  local output attempt status
  output="$(mktemp)" || return 1
  trap 'rm -f -- "$output"' EXIT
  for attempt in {1..45}; do
    if LC_ALL=C apt-get update >"$output" 2>&1; then
      cat "$output"
      return 0
    else
      status=$?
    fi
    if ((attempt == 45)) || ! grep -Eq '^E: Could not get lock .* It is held by process [0-9]+' "$output"; then
      cat "$output" >&2
      return "$status"
    fi
    if ((attempt == 1)); then info "等待系统 APT 操作完成"; fi
    sleep 4
  done
)

install_apt_packages() {
  DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=180 install -y "$@"
}

install_dependencies() {
  command -v apt-get >/dev/null 2>&1 || die "轻量版仅支持使用 apt 的 Debian/Ubuntu."
  update_apt_indexes &&
    install_apt_packages curl ca-certificates nginx openssl tar unzip qrencode jq sqlite3 util-linux iproute2
}

confirm_warp_install() {
  local answer
  command -v warp-cli >/dev/null 2>&1 && return 0
  read_input "确认安装 Cloudflare WARP 客户端? [y/N]: " answer || return 1
  is_confirmed "$answer" || die "已取消安装 Cloudflare WARP 客户端."
}

install_cloudflare_warp() {
  local mode="${1:-prompt}" codename key_file fingerprint
  command -v warp-cli >/dev/null 2>&1 && return
  [[ "$mode" == auto ]] || confirm_warp_install || return 1
  command -v apt-get >/dev/null 2>&1 ||
    die "无法自动安装: 当前系统没有 apt-get."
  detect_arch
  codename="$(
    # shellcheck disable=SC1091
    source /etc/os-release
    printf '%s' "${VERSION_CODENAME:-${UBUNTU_CODENAME:-}}"
  )"
  [[ "$codename" =~ ^[a-z0-9][a-z0-9-]*$ ]] ||
    die "无法识别 Debian/Ubuntu 发行版代号, 不能安全配置 Cloudflare 软件源."

  info "正在配置 Cloudflare 官方 APT 软件源并安装 cloudflare-warp..."
  if ! command -v curl >/dev/null 2>&1 || ! command -v gpg >/dev/null 2>&1; then
    update_apt_indexes && install_apt_packages curl ca-certificates gnupg || return 1
  fi
  key_file="$(mktemp)"
  if ! curl -fL --retry 3 --retry-all-errors --connect-timeout 10 --max-time 60 \
    https://pkg.cloudflareclient.com/pubkey.gpg -o "$key_file"; then
    rm -f "$key_file"
    die "Cloudflare 软件源签名密钥下载失败."
  fi
  fingerprint="$(gpg --show-keys --with-colons "$key_file" 2>/dev/null |
    awk -F: '$1 == "fpr" {print $10; exit}')"
  if [[ "$fingerprint" != "C068A2B5771775193CBE1F2F6E2DD2174FA1C3BA" ]]; then
    rm -f "$key_file"
    die "Cloudflare 软件源签名密钥指纹校验失败."
  fi
  if ! gpg --batch --yes --dearmor --output "${key_file}.gpg" "$key_file" ||
    ! install -m 644 "${key_file}.gpg" /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg ||
    ! printf 'deb [arch=%s signed-by=/usr/share/keyrings/cloudflare-warp-archive-keyring.gpg] https://pkg.cloudflareclient.com/ %s main\n' \
      "$ARCH" "$codename" >"$key_file" ||
    ! install -m 644 "$key_file" /etc/apt/sources.list.d/cloudflare-client.list; then
    rm -f -- "$key_file" "${key_file}.gpg"
    die "无法写入 Cloudflare 软件源和签名密钥."
  fi
  rm -f -- "$key_file" "${key_file}.gpg"
  update_apt_indexes ||
    die "Cloudflare 软件源不可用; 请检查系统版本和网络后重试."
  install_apt_packages cloudflare-warp ||
    die "cloudflare-warp 安装失败; 当前发行版可能不受 Cloudflare 支持."
  command -v warp-cli >/dev/null 2>&1 ||
    die "cloudflare-warp 已安装, 但找不到 warp-cli."
  green "Cloudflare WARP 客户端安装完成."
}

ensure_warp_registration() {
  local output answer
  warp-cli --accept-tos registration show >/dev/null 2>&1 && return
  output="$(mktemp)"
  if warp-cli --accept-tos registration new >"$output" 2>&1; then
    rm -f "$output"
    return
  fi
  if grep -qi "Old registration is still around" "$output"; then
    cat "$output" >&2
    rm -f "$output"
    read_input "确认删除并重新注册旧 WARP 注册? [y/N]: " answer
    is_confirmed "$answer" ||
      die "未清理旧 WARP 注册, 已取消启用."
    warp-cli --accept-tos registration delete >/dev/null 2>&1 ||
      die "旧 WARP 注册删除失败."
    warp-cli --accept-tos registration new >/dev/null ||
      die "WARP 客户端重新注册失败."
    return
  fi
  cat "$output" >&2
  rm -f "$output"
  die "WARP 客户端注册失败."
}

verify_github_asset() {
  local file="$1" repo="$2" release="$3" asset_name="$4" metadata expected
  metadata="$(mktemp)"
  download "https://api.github.com/repos/${repo}/releases/${release}" "$metadata"
  expected="$(jq -r --arg name "$asset_name" '
    .assets[] | select(.name == $name) | .digest // empty | select(startswith("sha256:")) | ltrimstr("sha256:")
  ' "$metadata" 2>/dev/null)" || expected=""
  rm -f "$metadata"
  [[ "$expected" =~ ^[a-fA-F0-9]{64}$ ]] || die "GitHub 未提供 ${asset_name} 的 SHA256, 拒绝安装."
  printf '%s  %s\n' "$expected" "$file" | sha256sum -c - >/dev/null ||
    die "${asset_name} SHA256 校验失败."
}


get_latest_stable_version() {
  local version
  version="$(curl -fsSL --connect-timeout 4 --max-time 8 "https://api.github.com/repos/$1/releases/latest" 2>/dev/null |
    jq -er '.tag_name | select(type == "string") | ltrimstr("v")' 2>/dev/null)" || version=""
  if [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then printf '%s\n' "$version"; else printf '%s\n' "$2"; fi
}

get_xray_version() { get_latest_stable_version XTLS/Xray-core "${1:-$DEFAULT_XRAY_VERSION}"; }
get_cloudflared_version() { get_latest_stable_version cloudflare/cloudflared "${1:-$DEFAULT_CLOUDFLARED_VERSION}"; }



stage_xray() {
  local version="${1:-}" target="$2" archive temp_dir
  [[ -n "$version" ]] || version="$(get_xray_version)"
  [[ -n "$version" ]] || die "无法确定 Xray 版本."
  if ! command -v unzip >/dev/null 2>&1; then
    info "正在安装 Xray 所需的 unzip..."
    update_apt_indexes && install_apt_packages unzip || return 1
  fi
  archive="$(mktemp --suffix=.zip)"
  download "https://github.com/XTLS/Xray-core/releases/download/v${version}/Xray-linux-${XRAY_ARCH}.zip" "$archive"
  verify_github_asset "$archive" "XTLS/Xray-core" "tags/v${version}" "Xray-linux-${XRAY_ARCH}.zip"
  temp_dir="$(mktemp -d)"
  unzip -qo "$archive" xray geosite.dat -d "$temp_dir"
  install -m 755 "$temp_dir/xray" "$target"
  install -m 644 "$temp_dir/geosite.dat" "${target}.geosite"
  "$target" version >/dev/null
  rm -rf "$archive" "$temp_dir"
}

stage_cloudflared() {
  local version="${1:-}" target="$2" suffix
  [[ -n "$version" ]] || version="$(get_cloudflared_version)"
  [[ -n "$version" ]] || die "无法确定 cloudflared 版本."
  [[ "$ARCH" == "amd64" ]] && suffix="amd64" || suffix="arm64"
  download "https://github.com/cloudflare/cloudflared/releases/download/${version}/cloudflared-linux-${suffix}" "$target"
  verify_github_asset "$target" "cloudflare/cloudflared" "tags/${version}" "cloudflared-linux-${suffix}"
  chmod 755 "$target"
  "$target" --version >/dev/null
}


local_xray_version() {
  "$BIN_DIR/xray" version 2>/dev/null | awk 'NR == 1 {print $2; exit}'
}

xray_check() {
  local binary="${1:-${BIN_DIR}/xray}" config="${2:-$XRAY_CONFIG}" output rc
  output="$(mktemp)"
  if XRAY_LOCATION_ASSET="$BIN_DIR" "$binary" run -test -c "$config" >"$output" 2>&1; then
    rm -f "$output"
    return 0
  else
    rc=$?
    filter_journal_noise <"$output" >&2 || true
    rm -f "$output"
    return "$rc"
  fi
}

local_cloudflared_version() {
  "$BIN_DIR/cloudflared" --version 2>/dev/null |
    awk '{for (i=1; i<=NF; i++) if ($i=="version") {print $(i+1); exit}}'
}


write_xray_config() (
  local tag protocol path port socks first=1 values host proxy_port username password core_protocol
  local config_target="${1:-$XRAY_CONFIG}" check_binary="${2:-$BIN_DIR/xray}" proxy_type outbound strategy domain category
  local direct_family="$OUTBOUND_IP_FAMILY"
  local mode rule_domains rule_geosites family categories alternate_family
  local -a warp_rules domains geosites
  umask 077
  ensure_nodes_config || return 1
  validate_environment || return 1
  validate_nodes_config
  if [[ "$direct_family" == auto ]] &&
    ip -6 route get 2606:4700:4700::1111 >/dev/null 2>&1 &&
    ! ip -4 route get 1.1.1.1 >/dev/null 2>&1; then
    direct_family=ipv6
  fi
  categories="$(warp_geosite_categories)" || return 1
  if [[ -n "$categories" && ! -s "$BIN_DIR/geosite.dat" ]]; then
    die "缺少 Xray geosite.dat, 请先运行 agx -v 更新组件."
  fi
  XRAY_CONFIG="$(mktemp --suffix=.json "${config_target}.XXXXXX")" || return 1
  trap 'rm -f -- "$XRAY_CONFIG"' EXIT
  printf '{"dns":{"servers":["localhost"]},' >"$XRAY_CONFIG" || return 1
  printf '"api":{"tag":"api","listen":"127.0.0.1:%s","services":["StatsService","HandlerService","RoutingService"]},' \
    "$XRAY_STATS_PORT" >>"$XRAY_CONFIG" || return 1
  printf '"stats":{},"policy":{"system":{"statsInboundUplink":true,"statsInboundDownlink":true,"statsOutboundUplink":true,"statsOutboundDownlink":true}},' \
    >>"$XRAY_CONFIG"
  printf '"log":{"access":"none","loglevel":"warning"},"inbounds":[\n' >>"$XRAY_CONFIG"
  while read_node tag protocol path port socks; do
    port=$((10#$port))
    ((first)) || printf ',\n' >>"$XRAY_CONFIG"; first=0
    core_protocol="$protocol"
    [[ "$protocol" == "vless-xhttp" ]] && core_protocol="vless"
    printf '{"protocol":"%s","tag":"%s","listen":"127.0.0.1","port":%s,' "$core_protocol" "$tag" "$port" >>"$XRAY_CONFIG"
    case "$protocol" in
      trojan) printf '"settings":{"clients":[{"password":"%s"}]},' "$UUID" >>"$XRAY_CONFIG" ;;
      vmess) printf '"settings":{"clients":[{"id":"%s","alterId":0}]},' "$UUID" >>"$XRAY_CONFIG" ;;
      vless|vless-xhttp) printf '"settings":{"clients":[{"id":"%s","level":0}],"decryption":"none"},' "$UUID" >>"$XRAY_CONFIG" ;;
      shadowsocks) printf '"settings":{"clients":[{"method":"%s","password":"%s"}],"network":"tcp,udp"},' "$SHADOWSOCKS_METHOD" "$UUID" >>"$XRAY_CONFIG" ;;
    esac
    case "$protocol" in
      vless-xhttp) printf '"streamSettings":{"network":"xhttp","security":"none","xhttpSettings":{"path":"%s","mode":"auto"}},' "$path" >>"$XRAY_CONFIG" ;;
      *) printf '"streamSettings":{"network":"ws","security":"none","wsSettings":{"path":"%s"}},' "$path" >>"$XRAY_CONFIG" ;;
    esac
    printf '"sniffing":{"enabled":true,"destOverride":["http","tls","quic"],"metadataOnly":false}}' >>"$XRAY_CONFIG"
  done <"$NODES_CONFIG"
  printf '\n],"outbounds":[{"protocol":"freedom","tag":"direct"%s},{"protocol":"blackhole","tag":"block"}' \
    "$(direct_outbound_fields "$direct_family")" >>"$XRAY_CONFIG"
  if [[ "$WARP_ENABLED" == 1 ]]; then
    WARP_DOMAINS="$(normalize_warp_domains "$WARP_DOMAINS")" || return 1
    WARP_GEOSITES="$(normalize_warp_geosites "$WARP_GEOSITES")" || return 1
    alternate_family=ipv6
    [[ "$WARP_IP_FAMILY" != ipv6 ]] || alternate_family=ipv4
    for family in "$WARP_IP_FAMILY" "$alternate_family"; do
      outbound=warp
      if [[ "$family" != "$WARP_IP_FAMILY" ]]; then
        grep -q "|warp:$family$" "$NODES_CONFIG" || break
        outbound="warp-$family"
      fi
      strategy="ForceIPv${family#ipv}"
      printf ',{"protocol":"socks","tag":"%s","targetStrategy":"%s","settings":{"address":"127.0.0.1","port":%s}}' \
        "$outbound" "$strategy" "$((10#$WARP_PROXY_PORT))" >>"$XRAY_CONFIG"
    done
  fi
  while read_node tag protocol path port socks; do
    case "$socks" in
      ""|direct) continue ;;
      direct:*)
        printf ',{"protocol":"freedom","tag":"direct-%s"%s}' "$tag" \
          "$(direct_outbound_fields "${socks#direct:}")" >>"$XRAY_CONFIG"
        ;;
      *)
        values="$(parse_node_proxy "$socks")" || return 1
        IFS='|' read -r proxy_type host proxy_port username password <<<"$values"
        printf ',{"protocol":"%s","tag":"socks-%s","settings":{"address":"%s","port":%s,"user":"%s","pass":"%s"}}' \
          "$proxy_type" "$tag" "$host" "$proxy_port" "$username" "$password" >>"$XRAY_CONFIG"
        ;;
    esac
  done <"$NODES_CONFIG"
  printf '],"routing":{"domainStrategy":"AsIs","rules":[' >>"$XRAY_CONFIG"; first=1
  if [[ "$WARP_ENABLED" == 1 ]]; then
    while read_node tag _ _ _ _ mode rule_domains rule_geosites family; do
      case "$mode" in
        off) continue ;;
        global) family="$WARP_IP_FAMILY"; rule_domains="$WARP_DOMAINS"; rule_geosites="$WARP_GEOSITES" ;;
        custom) family="${family#warp:}" ;;
      esac
      [[ -n "$rule_domains$rule_geosites" ]] || continue
      outbound=warp
      [[ "$family" == "$WARP_IP_FAMILY" ]] || outbound="warp-$family"
      ((first)) || printf ',' >>"$XRAY_CONFIG"; first=0
      printf '{"type":"field","inboundTag":["%s"],"outboundTag":"%s"' "$tag" "$outbound" >>"$XRAY_CONFIG"
      if [[ "$mode" == custom && "$rule_domains" == all ]]; then
        printf ',"network":"tcp,udp"}' >>"$XRAY_CONFIG"
        continue
      fi
      warp_rules=()
      IFS=',' read -ra domains <<<"$rule_domains"
      IFS=',' read -ra geosites <<<"$rule_geosites"
      for domain in "${domains[@]}"; do warp_rules+=("domain:$domain"); done
      for category in "${geosites[@]}"; do warp_rules+=("geosite:$category"); done
      printf ',"domain":[%s]}' "$(printf '"%s",' "${warp_rules[@]}" | sed 's/,$//')" >>"$XRAY_CONFIG"
    done <"$NODES_CONFIG"
  fi
  while read_node tag protocol path port socks; do
    [[ -n "$socks" && "$socks" != direct ]] || continue
    ((first)) || printf ',' >>"$XRAY_CONFIG"; first=0
    outbound="socks-$tag"
    case "$socks" in
      direct:*) outbound="direct-$tag" ;;
      http://*) printf '{"type":"field","inboundTag":["%s"],"network":"udp","outboundTag":"block"},' "$tag" >>"$XRAY_CONFIG" ;;
    esac
    printf '{"type":"field","inboundTag":["%s"],"outboundTag":"%s"}' "$tag" "$outbound" >>"$XRAY_CONFIG"
  done <"$NODES_CONFIG"
  ((first)) || printf ',' >>"$XRAY_CONFIG"
  printf '{"type":"field","network":"tcp,udp","outboundTag":"direct"}' >>"$XRAY_CONFIG"
  printf ']}}\n' >>"$XRAY_CONFIG"
  chmod 600 "$XRAY_CONFIG" || return 1
  xray_check "$check_binary" "$XRAY_CONFIG" || return 1
  mv -f -- "$XRAY_CONFIG" "$config_target"
)

subscription_index_rows() {
  local route file size format download bytes_attribute
  while IFS='|' read -r route file format; do
    size="$(stat -c %s "$file" 2>/dev/null || printf 0)"B
    bytes_attribute=" data-bytes=\"${size%B}\""
    if [[ "$route" == auto ]]; then
      format='<span data-adaptive="adaptive"></span>'
      size='<span data-adaptive="client"></span>'
      bytes_attribute=""
    fi
    download="$PROJECT_NAME.txt"
    case "$route" in clash) download="$PROJECT_NAME.yaml" ;; sing-box) download="$PROJECT_NAME.json" ;; esac
    printf '<div class="row"><div class="file-cell"><span class="file"><span class="file-icon"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M7 3.5h7l4 4V20H7Z"></path><path d="M14 3.5V8h4M10 12h5M10 15h5"></path></svg></span>%s</span></div><span class="format">%s</span><span class="size"%s>%s</span><button type="button" class="download file-qr" data-file="%s" title="QR" aria-label="QR %s"><svg viewBox="0 0 24 24" aria-hidden="true"><rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><path d="M14 14h3v3h-3zM20 14v.01M17 17h3v3h-3zM14 20h.01"/></svg><span class="download-label">QR</span></button><button type="button" class="download file-copy" data-file="%s"><svg viewBox="0 0 24 24" aria-hidden="true"><rect x="8" y="8" width="12" height="13" rx="2"/><path d="M16 8V3H3v13h5"/></svg><span class="download-label" data-i18n="copy"></span></button><a class="download file-open" href="%s" data-file="%s"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M13 21H4V3h9l5 5v5M13 3v5h5"></path><path d="M21 16h-6v6M15 16l7 7"></path></svg><span class="download-label" data-i18n="openFile"></span></a><a class="download file-download" data-file="%s" href="%s" download="%s"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3v12m-5-5 5 5 5-5M5 17v4h14v-4"/></svg><span class="download-label" data-i18n="download"></span></a></div>' \
      "$route" "$format" "$bytes_attribute" "$size" "$route" "$route" "$route" "$route" "$route" "$route" "$route" "$download"
  done <<EOF
raw|${SUB_FILE}|URI
auto|${SUB_BASE64_FILE}|Adaptive
base64|${SUB_BASE64_FILE}|Base64
clash|${SUB_CLASH_FILE}|YAML
sing-box|${SUB_SING_BOX_FILE}|JSON
EOF
}

write_subscription_panel() (
  local stage template language html rows modified modified_hidden
  stage="$(mktemp -d "${SUBSCRIPTION_DIR}/.panel.XXXXXX")" || return 1
  trap 'rm -rf -- "$stage"' EXIT
  template="$(cat <<'PANEL'
<!doctype html>
<html lang="@LANG@"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="light dark"><base href="/@UUID@/"><title>AGX Subscription</title><link rel="icon" type="image/svg+xml" href="logo-light.svg"><script>
const browserTheme = window.matchMedia('(prefers-color-scheme: dark)');
function updateFavicon() {
  document.querySelector('link[rel="icon"]').href = browserTheme.matches ? 'logo-dark.svg' : 'logo-light.svg';
}
updateFavicon();
browserTheme.addEventListener('change', updateFavicon);
function applyTheme(theme) { document.documentElement.dataset.theme = theme; }
try { applyTheme(localStorage.getItem('axr-theme') === 'dark' ? 'dark' : 'light'); } catch {}
</script><style>
:root{color-scheme:light;font-family:"Roboto Flex",Roboto,"Segoe UI","PingFang SC","Noto Sans SC","Microsoft YaHei",sans-serif;--surface:#fef7ff;--low:#f7f2fa;--mid:#f3edf7;--high:#ece6f0;--highest:#e6e0e9;--ink:#1d1b20;--muted:#49454f;--outline:#cac4d0;--primary:#6750a4;--on-primary:#fff;--container:#eaddff;--on-container:#21005d;--success:#b6f2cc;--on-success:#002111;--success-accent:#286a48;--error:#f9dedc;--on-error:#410e0b;--error-accent:#b3261e;--warn:#ffdf90;--on-warn:#241a00;--warn-accent:#715c00;--info:#dbe9ff;--on-info:#0b3b75}
:root[data-theme="dark"]{color-scheme:dark;--surface:#121218;--low:#191920;--mid:#202029;--high:#292832;--highest:#34323f;--ink:#e7e1ec;--muted:#c9c3d0;--outline:#494652;--primary:#cbc2ff;--on-primary:#332662;--container:#4c3f78;--on-container:#e7deff;--success:#143c2c;--on-success:#d6f6e4;--success-accent:#a9efca;--error:#5f1717;--on-error:#ffdad6;--error-accent:#ffb4ab;--warn:#4d4112;--on-warn:#ffe38a;--warn-accent:#f4d06f;--info:#1b385f;--on-info:#bdd9ff}
*{box-sizing:border-box}
html{min-width:320px;background:var(--surface);-webkit-text-size-adjust:100%;text-size-adjust:100%}
body{margin:0;min-width:320px;min-height:100dvh;overflow-x:hidden;overflow-y:auto;background:var(--surface);color:var(--ink);font-size:15px;line-height:1.5;text-rendering:optimizeLegibility}
a{color:inherit;text-decoration:none}
button{font:inherit}
button{cursor:pointer}
a:focus-visible,button:focus-visible{outline:3px solid var(--primary);outline-offset:3px}
[hidden]{display:none!important}
.topbar{position:sticky;top:0;z-index:20;height:72px;display:flex;align-items:center;justify-content:space-between;padding:0 24px 0 18px;background:var(--low);border-bottom:1px solid var(--outline)}
.brand{display:inline-flex;gap:12px;align-items:center;min-height:48px;font-size:22px;font-weight:700;letter-spacing:-.02em}
.brand img{width:44px;height:44px;flex:0 0 auto;display:block}
.brand .logo-dark,:root[data-theme="dark"] .brand .logo-light{display:none}
:root[data-theme="dark"] .brand .logo-dark{display:block}
.topbar-actions{display:flex;align-items:center;gap:12px}
.chip{display:inline-flex;align-items:center;min-height:38px;padding:0 16px;border-radius:999px;background:var(--container);color:var(--on-container);font-size:13px;font-weight:750;white-space:nowrap}
.rail{position:fixed;inset:72px auto 0 0;width:88px;padding:16px 8px;background:var(--low);border-right:1px solid var(--outline);display:flex;flex-direction:column;align-items:center;gap:8px;z-index:15}
.nav-item{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;width:64px;min-height:64px;padding:7px 4px;border-radius:22px;color:var(--muted);font-size:12px;font-weight:700;border:0;background:transparent;transition:background-color .16s ease,color .16s ease,opacity .16s ease,transform .16s ease}
.nav-item.active{background:var(--container);color:var(--on-container)}
.nav-item:hover:not(.disabled):not(.active){background:var(--high);color:var(--ink)}
.nav-item:active:not(.disabled){transform:scale(.97)}
.nav-item.license{margin-top:auto}
svg{width:22px;height:22px;fill:none;stroke:currentColor;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round}
.nav-item svg{width:23px;height:23px}
.shell{margin-left:88px;min-height:calc(100dvh - 72px);padding:32px 24px 48px;display:grid;place-items:center}
main{width:min(1160px,100%);min-height:0;display:flex;flex-direction:column;justify-content:center;gap:20px}
.view{min-height:0;animation:appear .24s ease-out}
.page-header{display:flex;justify-content:space-between;align-items:end;gap:20px;margin-bottom:22px;flex-wrap:wrap}
.eyebrow{margin:0 0 8px;color:var(--primary);font-size:12px;font-weight:800;letter-spacing:.12em;text-transform:uppercase}
h1{margin:0;font-size:clamp(34px,4.4vw,52px);font-weight:520;line-height:1.06;letter-spacing:-.035em;text-wrap:balance}
h2{font-size:21px;font-weight:620;letter-spacing:-.015em;margin:0 0 8px}
p{margin:0}
.button,.download{display:inline-flex;align-items:center;justify-content:center;gap:7px;min-width:44px;min-height:44px;border:0;border-radius:999px;font-family:inherit;transition:box-shadow .16s ease,background-color .16s ease,filter .16s ease,transform .16s ease}
.button{padding:0 22px;background:var(--primary);color:var(--on-primary);font-size:13.5px;font-weight:760}
.download{padding:0 14px;background:var(--container);color:var(--on-container);font-size:12px;font-weight:760}
.button:hover:not(:disabled){filter:brightness(1.06);transform:translateY(-1px)}
.download:hover{box-shadow:0 4px 12px color-mix(in srgb,var(--primary) 24%,transparent);background:color-mix(in srgb,var(--container) 88%,var(--primary));transform:translateY(-1px)}
.button:active:not(:disabled){transform:translateY(0) scale(.97)}
.download:active{background:color-mix(in srgb,var(--container) 80%,var(--primary));transform:translateY(0) scale(.96)}
.button:disabled,.download:disabled{opacity:.55;cursor:not-allowed;transform:none}
.icon-btn:hover:not(:disabled){filter:brightness(1.06);transform:translateY(-1px)}
.icon-btn.secondary:hover:not(:disabled){filter:none;background:var(--highest)}
.icon-btn:active:not(:disabled){transform:scale(.96)}
.files{overflow:hidden;border:1px solid var(--outline);border-radius:24px;background:var(--low)}
.row{display:grid;grid-template-columns:repeat(3,minmax(0,1fr)) 80px 84px 84px 112px;align-items:center;column-gap:12px;padding:0 20px;min-height:64px}
.row+.row{border-top:1px solid var(--outline)}
.row:not(.head){transition:background-color .16s ease}
.row:not(.head):hover{background:var(--high)}
.head{min-height:44px;background:var(--high);color:var(--primary);font-size:13px;font-weight:800;letter-spacing:.04em}
.row>*{text-align:center;justify-self:center}
.file-cell{justify-self:stretch;min-width:0}
.file{display:grid;grid-template-columns:34px minmax(0,1fr);align-items:center;gap:10px;width:128px;max-width:100%;margin:auto;padding:0;font-size:15.5px;font-weight:680;letter-spacing:-.01em;text-align:left;white-space:nowrap}
.file-icon{display:grid;place-items:center;width:34px;height:34px;border-radius:11px;background:var(--container);color:var(--on-container)}
.file-icon svg{width:18px;height:18px}
.format,.size{font-size:13.5px;color:var(--muted);font-variant-numeric:tabular-nums}
.row .download{width:100%;min-width:44px;height:44px;min-height:44px;padding:0 12px;flex-shrink:0}
.download svg{width:18px;height:18px;flex:0 0 auto;stroke-width:1.9}
.download-label{white-space:nowrap}
.action-head svg{display:none}
.theme-toggle{width:44px;height:44px;padding:0;display:grid;place-items:center;border:0;border-radius:50%;background:var(--highest);color:var(--ink);transition:background-color .16s ease,color .16s ease,transform .16s ease}
.theme-toggle:hover{background:var(--container);color:var(--on-container);transform:translateY(-1px)}
.theme-toggle:active{transform:scale(.96)}
.theme-toggle .sun{display:none}
:root[data-theme="dark"] .theme-toggle .sun{display:block}
:root[data-theme="dark"] .theme-toggle .moon{display:none}
.toast{position:fixed;left:50%;bottom:28px;transform:translateX(-50%);padding:13px 20px;max-width:calc(100% - 32px);border-radius:16px;background:var(--ink);color:var(--surface);box-shadow:0 4px 16px rgb(0 0 0 / .22);z-index:40;font-size:14px;font-weight:550}
.toast.error{background:var(--error);color:var(--on-error);border:1px solid var(--error-accent)}
.modal::backdrop{background:rgb(5 5 10 / .56);backdrop-filter:blur(6px)}
.modal:not([open]){display:none}
.modal{max-height:calc(100dvh - 24px);overflow:auto;background:var(--mid);color:var(--ink);border:1px solid var(--outline);border-radius:24px;padding:24px;width:min(360px,100%);display:flex;flex-direction:column;align-items:center;gap:14px;text-align:center;box-shadow:0 24px 80px rgb(0 0 0 / .42)}
.modal-title{margin:0}
.modal-qr{flex:none;width:min(240px,100%);aspect-ratio:1;background:#fff;border-radius:16px;padding:12px;border:1px solid var(--outline)}
.modal-qr img{width:100%;height:100%;display:block}
.modal-url{width:100%;font-size:12.5px;color:var(--muted);background:var(--high);padding:8px 12px;border-radius:12px;word-break:break-all;max-height:80px;overflow:auto}
.modal-actions{display:flex;align-items:center;gap:14px}
#qr-copy-feedback.error{color:var(--error-accent)}
.icon-btn{width:44px;height:44px;padding:0;display:grid;place-items:center;border:0;border-radius:50%;aspect-ratio:1;background:var(--primary);color:var(--on-primary);transition:background-color .16s ease,transform .16s ease,filter .16s ease}
.icon-btn.secondary{background:var(--high);color:var(--ink);border:1px solid var(--outline)}
.icon-btn svg{width:20px;height:20px}
noscript{display:block;color:var(--error-accent)}
@keyframes appear{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}}
@media(prefers-reduced-motion:reduce){*,*::before,*::after{animation:none!important;transition:none!important}}
@media(min-width:700px) and (min-height:650px){.head>.head-file{transform:translateX(-14px)}}
@media(max-width:1100px), (height < 650px){
  .row{grid-template-columns:minmax(116px,1fr) minmax(60px,.7fr) minmax(72px,.8fr) repeat(4,44px);column-gap:10px;padding:0 16px}
  .row .download{position:relative;width:44px;min-width:44px;height:44px;min-height:44px;aspect-ratio:1;padding:0;gap:0;border-radius:50%;flex:0 0 auto}
  .download-label,.head .action-head>span{display:none}
  .action-head svg{display:block;margin:auto}
  .shell{padding:24px 20px}
}
@media(width < 700px), (height < 650px){
  body{height:auto;min-height:100dvh;overflow:auto;overscroll-behavior-y:none}
  .topbar{height:56px;padding:0 16px}
  .brand{gap:10px;font-size:20px}
  .brand img{width:34px;height:34px}
  .rail{inset:auto 0 0;height:calc(64px + env(safe-area-inset-bottom));width:auto;flex-direction:row;align-items:stretch;padding:4px 4px calc(4px + env(safe-area-inset-bottom));border-right:0;border-top:1px solid var(--outline);gap:2px}
  .nav-item{flex:1;width:auto;min-width:0;min-height:54px;padding:4px 2px;border-radius:18px;font-size:10.5px;gap:2px;white-space:nowrap}
  .nav-item svg{width:20px;height:20px}
  .nav-item.license{margin-top:0}
  .shell{margin-left:0;display:block;min-height:auto;padding:16px 12px calc(76px + env(safe-area-inset-bottom))}
  main{width:min(720px,100%);margin:0 auto;gap:14px}
  .page-header{flex-direction:column;align-items:flex-start;gap:10px;margin-bottom:14px}
  .eyebrow{display:none}
  h1{font-size:28px}
  .chip{max-width:100%;min-height:30px;padding:0 12px;font-size:12px}
  .button{min-height:42px;padding:0 18px;line-height:1.3}
  .files{border-radius:18px}
  .files .head{display:none}
  .files .row:not(.head){grid-template-columns:max-content minmax(0,1fr) repeat(4,40px);grid-template-areas:"name name qr copy open dl" "format size qr copy open dl";gap:2px 6px;padding:11px 12px;min-height:0}
  .row>.file-cell{grid-area:name;min-width:0}
  .row>.format{grid-area:format}
  .row>.size{grid-area:size;padding-left:6px}
  .row>.format,.row>.size{justify-self:start;text-align:left;font-size:12px;line-height:1.3;white-space:nowrap}
  .row>.file-qr{grid-area:qr}
  .row>.file-copy{grid-area:copy}
  .row>.file-open{grid-area:open}
  .row>.file-download{grid-area:dl}
  .row .download{width:40px;min-width:40px;height:40px;min-height:40px;aspect-ratio:1;padding:0;gap:0;border-radius:50%;flex:0 0 auto;align-self:center;justify-self:center}
  .row .download svg{width:17px;height:17px}
  .file{display:block;width:auto;font-size:15px;line-height:1.3;overflow-wrap:anywhere}
  .file-icon{display:none}
  .toast{bottom:calc(76px + env(safe-area-inset-bottom))}
}
@media(width <= 350px){
  .files .row:not(.head){grid-template-columns:max-content minmax(0,1fr) repeat(4,36px);gap:2px 4px;padding:10px}
  .row .download{width:36px;min-width:36px;height:36px;min-height:36px}
  .row .download svg{width:16px;height:16px}
  .row>.size{padding-left:4px}
}
@media(width < 700px) and (max-height:680px), (height < 650px){
  .topbar{height:48px}
  .brand img{width:30px;height:30px}
  .rail{height:calc(56px + env(safe-area-inset-bottom))}
  .nav-item{min-height:46px;gap:2px}
  .toast{bottom:calc(64px + env(safe-area-inset-bottom))}
  .shell{padding-top:10px;padding-bottom:calc(66px + env(safe-area-inset-bottom))}
  .page-header{gap:6px;margin-bottom:8px}
  h1{font-size:24px}
  .chip{min-height:26px;padding:0 10px}
  .files .row:not(.head){padding-block:7px;row-gap:1px}
  .row .file{font-size:14.5px;line-height:1.2}
}
@media(max-height:620px){
  .shell{padding-bottom:calc(60px + env(safe-area-inset-bottom))}
  .files .row:not(.head){padding-block:5px}
}
@media(min-width:700px) and (650px <= height <= 720px){
  .shell{padding-top:18px;padding-bottom:18px}
  .page-header{margin-bottom:14px}
  h1{font-size:34px}
  .row{min-height:56px}
  .head{min-height:40px}
}
.status-card{border:1px solid var(--outline);background:var(--low);padding:24px;border-radius:24px}
.status-card.ok{background:var(--success);color:var(--on-success)}
.status-card.error,.check.error{background:var(--error);color:var(--on-error)}
.status-title{font-size:22px;font-weight:650;margin-bottom:8px}
.checks{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:8px;margin:16px 0}
.check{padding:8px;border-radius:12px;font-size:15px;background:var(--high);color:var(--ink)}
.check small{display:block;font-size:12px;overflow-wrap:anywhere}
.status-actions{display:flex;align-items:center;gap:16px}
.subscription-modified{margin:10px 0 0;font-size:13px;color:var(--muted);text-align:right}
@media(max-width:1100px), (height < 650px){.checks{grid-template-columns:repeat(2,minmax(0,1fr))}}
@media(width < 700px), (height < 650px){
  .check{font-size:13.5px}.status-card{padding:18px 20px;border-radius:20px}.status-title{font-size:19px}
}
@media(max-height:480px){
  .modal{padding:12px;gap:8px}.modal-qr{width:min(160px,100%)}
}
</style></head><body><header class="topbar"><a class="brand" href="./"><img class="logo-light" src="logo-light.svg" alt="Argo-Xray"><img class="logo-dark" src="logo-dark.svg" alt="Argo-Xray"><span>AGX</span></a><div class="topbar-actions"><button class="theme-toggle" id="theme-toggle" type="button" aria-label="Dark theme" aria-pressed="false"><svg class="moon" viewBox="0 0 24 24" aria-hidden="true"><path d="M20.8 13A9 9 0 0 1 11 3.2 9 9 0 1 0 20.8 13Z"/></svg><svg class="sun" viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="4"/><path d="M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.5 1.5m11 11L19 19M5 19l1.5-1.5m11-11L19 5"/></svg></button></div></header>
<nav class="rail" aria-label="Navigation"><a class="nav-item" href="#status" data-view="status"><svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="m7 12 3 3 7-7"/></svg><span data-i18n="status"></span></a><a class="nav-item" href="#subscriptions" data-view="subscriptions"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 7h6l2 2h8v11H4Z"/></svg><span data-i18n="subscriptions"></span></a><a class="nav-item license" href="https://raw.githubusercontent.com/Fiatnorm/Argo-Xray/refs/heads/main/LICENSE"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 14v8l6-2 6 2v-8"></path><circle cx="12" cy="9" r="8"></circle><circle cx="12" cy="9" r="3.5" fill="currentColor" stroke="none"></circle></svg><span data-i18n="license"></span></a><a class="nav-item" href="https://github.com/Fiatnorm/Argo-Xray" target="_blank" rel="noopener noreferrer"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M15 4h5v5M20 4L10 14M18 13v7H4V6h7"/></svg>GitHub</a></nav>
<div class="shell"><main><section class="view" id="subscriptions" hidden><header class="page-header"><div><p class="eyebrow">AGX</p><h1>Subscription</h1></div><span class="chip" data-i18n="count"></span></header><div class="files"><div class="row head" aria-hidden="true"><span class="head-file" data-i18n="file"></span><span data-i18n="format"></span><span data-i18n="bytes"></span><span class="action-head"><span>QR</span><svg viewBox="0 0 24 24" aria-hidden="true"><rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><path d="M14 14h3v3h-3zM20 14v.01M17 17h3v3h-3zM14 20h.01"/></svg></span><span class="action-head"><span data-i18n="copy"></span><svg viewBox="0 0 24 24" aria-hidden="true"><rect x="8" y="8" width="12" height="13" rx="2"/><path d="M16 8V3H3v13h5"/></svg></span><span class="action-head"><span data-i18n="openFile"></span><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M13 21H4V3h9l5 5v5M13 3v5h5"></path><path d="M21 16h-6v6M15 16l7 7"></path></svg></span><span class="action-head"><span data-i18n="download"></span><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3v12m-5-5 5 5 5-5M5 17v4h14v-4"/></svg></span></div>@ROWS@</div><p class="subscription-modified" @MODIFIED_HIDDEN@>Modified · <time>@MODIFIED@</time></p></section>
<section class="view" id="status" hidden><header class="page-header"><div><p class="eyebrow">AGX</p><h1 data-i18n="status"></h1></div></header><div class="status-card" id="status-card" role="status" aria-live="polite"><p class="status-title" id="status-title"></p><p id="status-detail"></p></div><div class="checks" id="checks"></div><div class="status-actions"><button class="button" id="recheck" data-i18n="recheck"></button><span id="checked-at"></span></div></section>
<noscript>JavaScript is required for status checks.</noscript></main></div>
<dialog class="modal" id="qr-modal" aria-labelledby="qr-modal-title">
  <h2 class="modal-title" id="qr-modal-title">QR</h2>
  <div class="modal-qr"><img id="qr-modal-img" alt="QR Code"></div>
  <div class="modal-url" id="qr-modal-url"></div>
  <div class="modal-actions">
    <button type="button" class="icon-btn" id="qr-modal-copy" title="Copy" aria-label="Copy"><svg viewBox="0 0 24 24" aria-hidden="true"><rect x="8" y="8" width="12" height="13" rx="2"/><path d="M16 8V3H3v13h5"/></svg></button>
    <form method="dialog"><button class="icon-btn secondary" title="Close" aria-label="Close" autofocus><svg viewBox="0 0 24 24" aria-hidden="true"><path d="m6 6 12 12M18 6 6 18"/></svg></button></form>
  </div>
  <p id="qr-copy-feedback" role="status" aria-live="polite" hidden></p>
</dialog>
<div id="copy-feedback" class="toast" role="status" aria-live="polite" hidden></div>
<script>
const lang=document.documentElement.lang.startsWith('en')?'en':'zh';
const words={zh:{status:'Status',subscriptions:'Subs',license:'License',count:'VLESS · VMess · Trojan · XHTTP · SS',file:'File',format:'Format',bytes:'Size',openFile:'Open',download:'Download',copy:'Copy',copied:'Copied',copyFailed:'Copy failed',darkTheme:'Dark theme',lightTheme:'Light theme',adaptive:'Adaptive',client:'By client',checking:'正在检查订阅中心...',ready:'订阅中心运行正常',failed:'订阅中心检查失败',detail:'已检查订阅文件, 入口和页面资源.',limited:'此检查确认订阅中心可访问, 不代表节点连接测试.',recheck:'Check again',checked:'Checked at',loading:'正在加载...'},en:{status:'Status',subscriptions:'Subs',license:'License',count:'VLESS · VMess · Trojan · XHTTP · SS',file:'File',format:'Format',bytes:'Size',openFile:'Open',download:'Download',copy:'Copy',copied:'Copied',copyFailed:'Copy failed',darkTheme:'Dark theme',lightTheme:'Light theme',adaptive:'Adaptive',client:'By client',checking:'Checking the subscription center...',ready:'Subscription center is running successfully',failed:'Subscription center check failed',detail:'Subscription files, endpoints and page assets checked.',limited:'This verifies subscription access, not proxy connectivity.',recheck:'Check again',checked:'Checked at',loading:'Loading...'}};
const t=words[lang];document.querySelectorAll('[data-bytes]').forEach(e=>{const n=Number(e.dataset.bytes);e.textContent=n>=1000?Number((n/1000).toFixed(2))+'KB':n+'B'});document.querySelectorAll('[data-i18n]').forEach(e=>e.textContent=t[e.dataset.i18n]);document.querySelector('nav').ariaLabel=lang==='zh'?'导航':'Navigation';document.querySelectorAll('[data-adaptive]').forEach(e=>e.textContent=t[e.dataset.adaptive]);document.querySelectorAll('a[download] svg').forEach(e=>e.setAttribute('aria-hidden','true'));document.querySelectorAll('.file-open').forEach(e=>{e.setAttribute('aria-label',t.openFile+' '+e.dataset.file);e.title=t.openFile});document.querySelectorAll('.file-download').forEach(e=>e.setAttribute('aria-label',t.download+' '+e.dataset.file));
const themeButton=document.getElementById('theme-toggle');
function updateThemeButton(){const dark=document.documentElement.dataset.theme==='dark';themeButton.setAttribute('aria-pressed',String(dark));themeButton.setAttribute('aria-label',dark?t.lightTheme:t.darkTheme);themeButton.title=dark?t.lightTheme:t.darkTheme}
updateThemeButton();themeButton.addEventListener('click',()=>{const theme=document.documentElement.dataset.theme==='dark'?'light':'dark';applyTheme(theme);try{localStorage.setItem('axr-theme',theme)}catch{}updateThemeButton()});

function copyFeedback(message,error=false,feedbackId='copy-feedback'){const toast=document.getElementById(feedbackId);clearTimeout(Number(toast.dataset.timer));toast.textContent=message;toast.classList.toggle('error',error);toast.hidden=false;toast.dataset.timer=setTimeout(()=>toast.hidden=true,2400)}
async function copySubscription(button, url, file, feedbackId) {
  button.disabled = true;
  try {
    if (navigator.clipboard && window.isSecureContext) {
      await navigator.clipboard.writeText(url);
    } else {
      const input = document.createElement('textarea');
      input.value = url;
      input.style.cssText = 'position:fixed;opacity:0;pointer-events:none';
      (button.closest('dialog') || document.body).append(input);
      try {
        input.select();
        if (!document.execCommand('copy')) throw Error('Clipboard unavailable');
      } finally {
        input.remove();
        button.disabled = false;
        button.focus();
      }
    }
    copyFeedback(t.copied + ' · ' + file, false, feedbackId);
  } catch {
    copyFeedback(t.copyFailed, true, feedbackId);
  } finally {
    button.disabled = false;
  }
}
document.querySelectorAll('.file-copy').forEach(button => {
  button.setAttribute('aria-label', t.copy + ' ' + button.dataset.file);
  button.addEventListener('click', () => copySubscription(
    button, new URL(button.dataset.file, document.baseURI).href, button.dataset.file));
});
const qrModal = document.getElementById('qr-modal');
const qrImage = document.getElementById('qr-modal-img');
let qrUrl, qrFile;
document.querySelectorAll('.file-qr').forEach(button => button.addEventListener('click', () => {
  qrFile = button.dataset.file;
  qrUrl = new URL(qrFile, document.baseURI).href;
  document.getElementById('qr-modal-title').textContent = qrFile.toUpperCase() + ' QR';
  document.getElementById('qr-modal-url').textContent = qrUrl;
  qrImage.src = qrFile + '-qr.svg';
  qrModal.showModal();
}));
document.getElementById('qr-modal-copy').addEventListener('click', event => {
  copySubscription(event.currentTarget, qrUrl, qrFile, 'qr-copy-feedback');
});
qrModal.addEventListener('close', () => {
  document.getElementById('qr-copy-feedback').hidden = true;
});
qrModal.addEventListener('click', event => {
  if (event.target !== qrModal) return;
  const {left, right, top, bottom} = qrModal.getBoundingClientRect();
  if (event.clientX < left || event.clientX > right || event.clientY < top || event.clientY > bottom) qrModal.close();
});

let checkRunning=false;
async function checkStatus(){if(checkRunning)return;checkRunning=true;document.getElementById('recheck').disabled=true;const card=document.getElementById('status-card');card.className='status-card';document.getElementById('status-title').textContent=t.checking;document.getElementById('status-detail').textContent=t.limited;const probes=[['raw','raw'],['base64','base64'],['clash','clash'],['sing-box','sing-box'],['auto','auto'],['HTML','index.html'],['SVG',document.querySelector('link[rel="icon"]').getAttribute('href')],['QR','auto-qr.svg']];const results=await Promise.all(probes.map(async([label,url])=>{try{const response=await fetch(url,{cache:'no-store',signal:AbortSignal.timeout(8000)});const body=await response.text();if(!response.ok)throw Error('HTTP '+response.status);if(!body.trim())throw Error('Empty response');if(url==='sing-box'){const data=JSON.parse(body);if(!Array.isArray(data.outbounds))throw Error('Invalid outbounds')}if(url==='raw'&&!body.trim().split(/\r?\n/).every(line=>/^(vless|vmess|trojan|ss):\/\//.test(line)))throw Error('Invalid URI');if(url==='base64'){if(!/^(vless|vmess|trojan|ss):\/\//.test(atob(body.trim())))throw Error('Invalid Base64')}if(url==='clash'&&!/^proxies:/m.test(body))throw Error('Invalid YAML');if(url==='auto'){let valid=false;try{valid=/^(vless|vmess|trojan|ss):\/\//.test(atob(body.trim()))}catch{}if(!valid&&!/^proxies:/m.test(body)){const data=JSON.parse(body);if(!Array.isArray(data.outbounds))throw Error('Invalid subscription')}}if(url==='index.html'&&!body.includes('data-view="status"'))throw Error('Invalid HTML');if(url.endsWith('.svg')&&!body.includes('<svg'))throw Error('SVG');return{label,ok:true}}catch(error){return{label,ok:false,reason:error.name==='TimeoutError'?'Timeout':error.message||'Network error'}}}));const ok=results.every(r=>r.ok);card.classList.add(ok?'ok':'error');document.getElementById('status-title').textContent=ok?t.ready:t.failed;document.getElementById('status-detail').textContent=t.limited;document.getElementById('checks').replaceChildren(...results.map(r=>{const e=document.createElement('div');e.className='check'+(r.ok?'':' error');e.textContent=(r.ok?'✓ ':'✗ ')+r.label;if(!r.ok){const reason=document.createElement('small');reason.textContent=r.reason;e.append(reason)}return e}));document.getElementById('checked-at').textContent=t.checked+' · '+new Date().toLocaleTimeString(lang==='zh'?'zh-CN':'en-GB');checkRunning=false;document.getElementById('recheck').disabled=false}
document.getElementById('recheck').addEventListener('click',checkStatus);
function navigate(){const name=['status'].includes(location.hash.slice(1))?location.hash.slice(1):'subscriptions';document.querySelectorAll('.view').forEach(e=>e.hidden=e.id!==name);document.querySelectorAll('[data-view]').forEach(e=>{const active=e.dataset.view===name;e.classList.toggle('active',active);if(active)e.setAttribute('aria-current','page');else e.removeAttribute('aria-current')});if(name==='status')checkStatus()}
document.querySelectorAll('[data-view]').forEach(e=>e.addEventListener('click',event=>{event.preventDefault();location.hash=e.dataset.view}));window.addEventListener('hashchange',navigate);navigate();
</script></body></html>
PANEL
  )" || return 1
  rows="$(subscription_index_rows)" || return 1
  modified_hidden=""
  modified="$(LC_ALL=C date -r "$SUB_FILE" '+%d %b %Y %H:%M:%S %Z' 2>/dev/null)" || modified_hidden=hidden
  for language in zh en; do
    html="${template//@LANG@/$language}"
    html="${html//@UUID@/$UUID}"
    html="${html//@MODIFIED@/$modified}"
    html="${html//@MODIFIED_HIDDEN@/$modified_hidden}"
    html="${html//@ROWS@/$rows}"
    printf '%s\n' "$html" >"$stage/index.$language.html" || return 1
  done
  cp "$stage/index.${UI_LANGUAGE}.html" "$stage/index.html" || return 1
  base64 -d >"$stage/logo-light.svg" <<'LOGO_LIGHT' || return 1
PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0idXRmLTgiPz4KPHN2ZyB2ZXJzaW9uPSIxLjEi
IGlkPSJsb2dvIgogIHhtbG5zPSJodHRwOi8vd3d3LnczLm9yZy8yMDAwL3N2ZyIKICB4bWxuczp4
bGluaz0iaHR0cDovL3d3dy53My5vcmcvMTk5OS94bGluayIgeD0iMHB4IiB5PSIwcHgiIHZpZXdC
b3g9IjAgMCAxMDAwIDEwMDAiIHN0eWxlPSJlbmFibGUtYmFja2dyb3VuZDpuZXcgMCAwIDEwMDAg
MTAwMDsiIHhtbDpzcGFjZT0icHJlc2VydmUiPgogIDxwb2x5Z29uIHBvaW50cz0iNTMwLDUzMCA5
MDAsNTMwIDY1MCw2NTAgNTMwLDEwMDAgIi8+CiAgPHBvbHlnb24gcG9pbnRzPSI0NzAsNTMwIDQ3
MCw5MDAgMzUwLDY1MCAwLDUzMCAiLz4KICA8cG9seWdvbiBwb2ludHM9IjUzMCw0NzAgNTMwLDEw
MCA2NTAsMzUwIDEwMDAsNDcwICIvPgogIDxwb2x5Z29uIHBvaW50cz0iNDcwLDQ3MCAxMDAsNDcw
IDM1MCwzNTAgNDcwLDAgIi8+Cjwvc3ZnPgo=
LOGO_LIGHT
  base64 -d >"$stage/logo-dark.svg" <<'LOGO_DARK' || return 1
PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0idXRmLTgiPz4KPHN2ZyB2ZXJzaW9uPSIxLjEi
IGlkPSJsb2dvIgogIHhtbG5zPSJodHRwOi8vd3d3LnczLm9yZy8yMDAwL3N2ZyIKICB4bWxuczp4
bGluaz0iaHR0cDovL3d3dy53My5vcmcvMTk5OS94bGluayIgeD0iMHB4IiB5PSIwcHgiIHZpZXdC
b3g9IjAgMCAxMDAwIDEwMDAiIHN0eWxlPSJlbmFibGUtYmFja2dyb3VuZDpuZXcgMCAwIDEwMDAg
MTAwMDsiIHhtbDpzcGFjZT0icHJlc2VydmUiPgogIDxwb2x5Z29uIGZpbGw9IiNkZmRmZDYiIHBv
aW50cz0iNTMwLDUzMCA5MDAsNTMwIDY1MCw2NTAgNTMwLDEwMDAgIi8+CiAgPHBvbHlnb24gZmls
bD0iI2RmZGZkNiIgcG9pbnRzPSI0NzAsNTMwIDQ3MCw5MDAgMzUwLDY1MCAwLDUzMCAiLz4KICA8
cG9seWdvbiBmaWxsPSIjZGZkZmQ2IiBwb2ludHM9IjUzMCw0NzAgNTMwLDEwMCA2NTAsMzUwIDEw
MDAsNDcwICIvPgogIDxwb2x5Z29uIGZpbGw9IiNkZmRmZDYiIHBvaW50cz0iNDcwLDQ3MCAxMDAs
NDcwIDM1MCwzNTAgNDcwLDAgIi8+Cjwvc3ZnPgo=
LOGO_DARK
  chmod 644 "$stage"/* || return 1
  for html in index.zh.html index.en.html logo-light.svg logo-dark.svg index.html; do
    mv -f -- "$stage/$html" "$SUBSCRIPTION_DIR/$html" || return 1
  done
)

generate_subscription_qr() {
  local route
  for route in raw auto base64 clash sing-box; do
    qrencode -t SVG -o "$SUBSCRIPTION_DIR/subscription.$route.svg" "https://${ARGO_DOMAIN}/${UUID}/$route" || return 1
  done
}

write_nginx_config() (
  local tag protocol path port socks
  ensure_nodes_config || return 1
  validate_environment || return 1
  validate_nodes_config
  local staged
  staged="$(mktemp "${NGINX_CONFIG}.XXXXXX")" || return 1
  trap 'rm -f -- "$staged"' EXIT
  cat >"$staged" <<EOF || return 1
map \$http_user_agent \$agx_subscription_file {
    default ${SUB_BASE64_FILE};
    ~*v2rayN(?!g) ${SUBSCRIPTION_DIR}/subscription.v2rayn;
    ~*(neko|throne) ${SUBSCRIPTION_DIR}/subscription.throne;
    ~*shadowrocket ${SUBSCRIPTION_DIR}/subscription.shadowrocket;
    ~*(v2rayng|karing|hiddify|streisand|loon|quantumult|surge|egern|v2box|foxray|kitsunebi) ${SUB_BASE64_FILE};
    ~*(clash|mihomo|stash|nyanpasu|surfboard) ${SUB_CLASH_FILE};
    ~*(sing-box|singbox|sfi|sfa|sfm) ${SUB_SING_BOX_FILE};
}

server {
    listen 127.0.0.1:$((10#$ORIGIN_PORT));
    server_name ${ARGO_DOMAIN};

EOF
  while read_node tag protocol path port socks; do
    port=$((10#$port))
    if [[ "$protocol" == "vless-xhttp" ]]; then
      cat >>"$staged" <<EOF || return 1
    location ^~ ${path}/ {
        proxy_pass http://127.0.0.1:${port};
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For "";
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_redirect off;
        proxy_buffering off;
        proxy_request_buffering off;
        proxy_max_temp_file_size 0;
        chunked_transfer_encoding on;
        tcp_nodelay on;
        proxy_read_timeout 1h;
        proxy_send_timeout 1h;
        client_max_body_size 0;
        client_body_timeout 1h;
    }
EOF
    else
      cat >>"$staged" <<EOF || return 1
    location = ${path} {
        if (\$http_upgrade !~* ^websocket$) { return 404; }
        proxy_pass http://127.0.0.1:${port};
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For "";
        proxy_set_header Host \$host;
        proxy_redirect off;
        proxy_buffering off;
        proxy_read_timeout 1h;
        proxy_send_timeout 1h;
    }
EOF
    fi
  done <"$NODES_CONFIG"
  cat >>"$staged" <<EOF || return 1
    location = /${UUID} {
        return 302 /${UUID}/;
    }
    location = /${UUID}/ {
        alias ${SUBSCRIPTION_DIR}/;
        index index.html;
    }
    location = /${UUID}/index.html {
        default_type text/html;
        alias ${SUBSCRIPTION_DIR}/index.html;
    }
    location = /${UUID}/index.zh.html {
        default_type text/html;
        alias ${SUBSCRIPTION_DIR}/index.zh.html;
    }
    location = /${UUID}/index.en.html {
        default_type text/html;
        alias ${SUBSCRIPTION_DIR}/index.en.html;
    }
    location = /${UUID}/favicon.svg {
        default_type image/svg+xml;
        alias ${SUBSCRIPTION_DIR}/logo-light.svg;
    }
    location = /${UUID}/logo-light.svg {
        default_type image/svg+xml;
        alias ${SUBSCRIPTION_DIR}/logo-light.svg;
    }
    location = /${UUID}/logo-dark.svg {
        default_type image/svg+xml;
        alias ${SUBSCRIPTION_DIR}/logo-dark.svg;
    }
    location = /${UUID}/auto-qr.svg {
        default_type image/svg+xml;
        alias ${SUB_AUTO_QR_FILE};
    }
EOF
  local route file media_type
  for route in raw base64 clash sing-box; do
    cat >>"$staged" <<EOF || return 1
    location = /${UUID}/$route-qr.svg {
        default_type image/svg+xml;
        alias ${SUBSCRIPTION_DIR}/subscription.$route.svg;
    }
EOF
  done
  local extension
  while IFS='|' read -r route file media_type; do
    case "$route" in clash) extension=.yaml ;; sing-box) extension=.json ;; raw|base64) extension=.txt ;; auto) extension="" ;; esac
    cat >>"$staged" <<EOF || return 1
    location = /${UUID}/$route {
        default_type $media_type;
        add_header Profile-Title "base64:QXJnby1YcmF5";
        add_header Profile-Update-Interval 24;
        add_header Content-Disposition 'inline; filename="$PROJECT_NAME$extension"';
        add_header Vary User-Agent;
        add_header Cache-Control "private, no-store";
        alias $file;
    }
EOF
  done <<EOF
auto|\$agx_subscription_file|text/plain
raw|${SUB_FILE}|text/plain
base64|${SUB_BASE64_FILE}|text/plain
clash|${SUB_CLASH_FILE}|text/yaml
sing-box|${SUB_SING_BOX_FILE}|text/plain
EOF
  cat >>"$staged" <<EOF || return 1
    location / { return 404; }
}
EOF
  chmod 644 "$staged" && mv -f -- "$staged" "$NGINX_CONFIG" || return 1
  nginx -t
)

write_unit_file() (
  local target="$1" candidate
  candidate="$(mktemp "${target}.XXXXXX")" || return 1
  trap 'rm -f -- "$candidate"' EXIT
  cat >"$candidate" || return 1
  if cmp -s -- "$candidate" "$target"; then
    chmod 600 "$target"
  else
    chmod 600 "$candidate" && mv -f -- "$candidate" "$target"
  fi
)

write_services() {
  write_unit_file "/etc/systemd/system/${CORE_SERVICE}.service" <<EOF || return 1
[Unit]
Description=Argo-Xray Xray core
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=root
WorkingDirectory=${WORK_DIR}
Environment=XRAY_LOCATION_ASSET=${BIN_DIR}
ExecStart=${BIN_DIR}/xray run -c ${XRAY_CONFIG}
ExecStop=-${LOCAL_SCRIPT} --traffic-collect
Restart=on-failure
RestartSec=10
LimitNOFILE=infinity
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
EOF
  write_unit_file "/etc/systemd/system/${ARGO_SERVICE}.service" <<EOF || return 1
[Unit]
Description=Argo-Xray Cloudflare 固定隧道
After=network-online.target nginx.service
Wants=network-online.target

[Service]
Type=simple
ExecStart=${BIN_DIR}/cloudflared tunnel --edge-ip-version auto --protocol http2 --no-autoupdate run --token ${ARGO_TOKEN}
Restart=on-failure
RestartSec=5
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
EOF
  write_unit_file "/etc/systemd/system/${TRAFFIC_SERVICE}.service" <<EOF || return 1
[Unit]
Description=Argo-Xray 流量统计采集
After=${CORE_SERVICE}.service

[Service]
Type=oneshot
User=root
ExecStart=-${LOCAL_SCRIPT} --traffic-collect
NoNewPrivileges=true
EOF
  write_unit_file "/etc/systemd/system/${TRAFFIC_TIMER}.timer" <<EOF
[Unit]
Description=Argo-Xray 流量统计定时器

[Timer]
OnCalendar=minutely
AccuracySec=10s
Persistent=true
Unit=${TRAFFIC_SERVICE}.service

[Install]
WantedBy=timers.target
EOF
}

traffic_schema_sql() {
  cat <<'SQL'
PRAGMA journal_mode=WAL;
BEGIN IMMEDIATE;
CREATE TABLE IF NOT EXISTS meta (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS totals (
  kind TEXT NOT NULL CHECK (kind IN ('inbound', 'outbound')),
  tag TEXT NOT NULL,
  uplink INTEGER NOT NULL DEFAULT 0 CHECK (uplink >= 0),
  downlink INTEGER NOT NULL DEFAULT 0 CHECK (downlink >= 0),
  updated_at TEXT NOT NULL,
  PRIMARY KEY (kind, tag)
);
CREATE TABLE IF NOT EXISTS baselines (
  core TEXT NOT NULL,
  counter_name TEXT NOT NULL,
  process_token TEXT NOT NULL,
  value INTEGER NOT NULL CHECK (value >= 0),
  PRIMARY KEY (core, counter_name)
);
INSERT INTO meta(key, value) VALUES('started_at', datetime('now', 'localtime'))
  ON CONFLICT(key) DO NOTHING;
SQL
}

ensure_traffic_database() (
  command -v sqlite3 >/dev/null 2>&1 || return 1
  ensure_project_layout || return 1
  umask 077
  { traffic_schema_sql; printf '%s\n' 'COMMIT;'; } |
    sqlite3 -batch -bail -cmd '.timeout 5000' "$TRAFFIC_DB" >/dev/null || return 1
  chmod 600 "$TRAFFIC_DB"
)

traffic_stats_samples() {
  jq -r '
    (.stat // []) |
    if type != "array" then error("invalid Xray statistics response") else .[] end |
    select((.name | type) == "string") |
    select(.name | test("^(inbound|outbound)>>>[A-Za-z0-9_-]+>>>traffic>>>(uplink|downlink)$")) |
    (.value // 0 | tostring) as $value |
    select($value | test("^[0-9]+$")) |
    [.name, $value] | @tsv
  '
}

traffic_collect() (
  local pid start_time process_token stats_json samples actual_binary
  traffic_collect_fail() {
    printf '%s\n' "$1" >"$TRAFFIC_ERROR_FILE" 2>/dev/null || true
    chmod 600 "$TRAFFIC_ERROR_FILE" 2>/dev/null || true
    exit 1
  }
  command -v jq >/dev/null 2>&1 || traffic_collect_fail "系统缺少 jq。"
  if [[ ! -d "$DATA_DIR" ]]; then
    ensure_project_layout || traffic_collect_fail "无法初始化 SQLite 流量账本。"
  fi
  umask 077
  exec 9>"${DATA_DIR}/traffic.lock"
  flock -w 10 9 || traffic_collect_fail "流量账本正忙。"
  chmod 600 "${DATA_DIR}/traffic.lock"

  pid="$(systemctl show "$CORE_SERVICE" -p MainPID --value 2>/dev/null || true)"
  [[ "$pid" =~ ^[1-9][0-9]*$ && -r "/proc/${pid}/stat" ]] ||
    traffic_collect_fail "代理核心未运行或无法读取进程信息."
  actual_binary="$(readlink -f "/proc/${pid}/exe" 2>/dev/null || true)"
  actual_binary="${actual_binary% (deleted)}"
  [[ "${actual_binary##*/}" == "xray" ]] || traffic_collect_fail "当前运行进程不是 Xray。"
  start_time="$(awk '{print $22}' "/proc/${pid}/stat" 2>/dev/null || true)"
  [[ "$start_time" =~ ^[0-9]+$ ]] || traffic_collect_fail "无法读取代理核心启动标识。"
  process_token="${pid}:${start_time}"

  stats_json="$(timeout 10 "/proc/${pid}/exe" api statsquery --server="127.0.0.1:${XRAY_STATS_PORT}" 2>/dev/null)" ||
    traffic_collect_fail "Xray Stats API 暂不可读, 请检查核心配置."
  samples="$(traffic_stats_samples <<<"$stats_json")" ||
    traffic_collect_fail "Stats API 返回了无法解析的计数数据."

  {
    traffic_schema_sql
    printf '%s\n' 'CREATE TEMP TABLE samples (counter_name TEXT PRIMARY KEY, kind TEXT NOT NULL, tag TEXT NOT NULL, direction TEXT NOT NULL, process_token TEXT NOT NULL, value INTEGER NOT NULL);'
    while IFS=$'\t' read -r counter_name value; do
      [[ "$counter_name" =~ ^(inbound|outbound)\>\>\>([A-Za-z0-9_-]+)\>\>\>traffic\>\>\>(uplink|downlink)$ ]] || continue
      printf "INSERT INTO samples VALUES('%s','%s','%s','%s','%s',%s);\n" \
        "$counter_name" "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}" \
        "$process_token" "$value"
    done <<<"$samples"
    cat <<SQL
WITH deltas AS (
  SELECT s.kind, s.tag, s.direction,
    CASE WHEN b.process_token = s.process_token AND s.value >= b.value
      THEN s.value - b.value ELSE s.value END AS delta
  FROM samples AS s
  LEFT JOIN baselines AS b
    ON b.core = 'xray' AND b.counter_name = s.counter_name
)
INSERT INTO totals(kind, tag, uplink, downlink, updated_at)
SELECT kind, tag,
  SUM(CASE WHEN direction = 'uplink' THEN delta ELSE 0 END),
  SUM(CASE WHEN direction = 'downlink' THEN delta ELSE 0 END),
  datetime('now', 'localtime')
FROM deltas WHERE 1 GROUP BY kind, tag
ON CONFLICT(kind, tag) DO UPDATE SET
  uplink = totals.uplink + excluded.uplink,
  downlink = totals.downlink + excluded.downlink,
  updated_at = excluded.updated_at;
INSERT INTO baselines(core, counter_name, process_token, value)
SELECT 'xray', counter_name, process_token, value FROM samples WHERE 1
ON CONFLICT(core, counter_name) DO UPDATE SET
  process_token = excluded.process_token,
  value = excluded.value;
INSERT INTO meta(key, value) VALUES('last_collect_at', datetime('now', 'localtime'))
ON CONFLICT(key) DO UPDATE SET value = excluded.value;
COMMIT;
SQL
  } | sqlite3 -batch -bail -cmd '.timeout 5000' "$TRAFFIC_DB" >/dev/null ||
    traffic_collect_fail "写入 SQLite 流量账本失败。"
  chmod 600 "$TRAFFIC_DB" || traffic_collect_fail "无法设置 SQLite 流量账本权限。"
  rm -f "$TRAFFIC_ERROR_FILE"
)

traffic_timer_running() {
  case "$(systemctl show "${TRAFFIC_TIMER}.timer" -p SubState --value 2>/dev/null)" in
    waiting|running) return 0 ;;
    *) return 1 ;;
  esac
}

ensure_traffic_timer_running() {
  traffic_timer_running && return 0
  [[ -f "/etc/systemd/system/${TRAFFIC_SERVICE}.service" &&
    -f "/etc/systemd/system/${TRAFFIC_TIMER}.timer" ]] || return 1
  systemctl daemon-reload >/dev/null 2>&1 &&
    systemctl enable "${TRAFFIC_TIMER}.timer" >/dev/null 2>&1 &&
    systemctl restart "${TRAFFIC_TIMER}.timer" >/dev/null 2>&1 &&
    traffic_timer_running
}

traffic_reset() (
  local clear_baselines=0
  if systemctl is-active --quiet "$CORE_SERVICE"; then
    traffic_collect || die "当前核心的统计计数读取失败, 未重置历史数据."
  else
    clear_baselines=1
  fi
  ensure_traffic_database || die "缺少 SQLite, 无法重置流量统计."
  exec 9>"${DATA_DIR}/traffic.lock"
  flock -w 10 9 || die "流量数据库正忙, 请稍后重试."
  if ((clear_baselines)); then
    sqlite3 "$TRAFFIC_DB" "BEGIN IMMEDIATE; DELETE FROM totals; DELETE FROM baselines; INSERT INTO meta(key,value) VALUES('reset_at',datetime('now','localtime')) ON CONFLICT(key) DO UPDATE SET value=excluded.value; COMMIT;"
  else
    sqlite3 "$TRAFFIC_DB" "BEGIN IMMEDIATE; DELETE FROM totals; INSERT INTO meta(key,value) VALUES('reset_at',datetime('now','localtime')) ON CONFLICT(key) DO UPDATE SET value=excluded.value; COMMIT;"
  fi
)

traffic_rename_tag() (
  local old_tag="$1" new_tag="$2"
  [[ "$old_tag" != "$new_tag" && -f "$TRAFFIC_DB" ]] || return 0
  ensure_traffic_database || return 1
  exec 9>"${DATA_DIR}/traffic.lock"
  flock -w 10 9 || return 1
  sqlite3 -batch -bail "$TRAFFIC_DB" <<SQL
BEGIN IMMEDIATE;
CREATE TEMP TABLE tag_changes (kind TEXT, previous TEXT, replacement TEXT);
INSERT INTO tag_changes VALUES
  ('inbound', '${old_tag}', '${new_tag}'),
  ('outbound', 'socks-${old_tag}', 'socks-${new_tag}'),
  ('outbound', 'direct-${old_tag}', 'direct-${new_tag}');
INSERT INTO totals(kind, tag, uplink, downlink, updated_at)
SELECT t.kind, c.replacement, t.uplink, t.downlink, t.updated_at
FROM totals t JOIN tag_changes c ON t.kind = c.kind AND t.tag = c.previous
WHERE 1
ON CONFLICT(kind, tag) DO UPDATE SET
  uplink = totals.uplink + excluded.uplink,
  downlink = totals.downlink + excluded.downlink,
  updated_at = excluded.updated_at;
DELETE FROM totals WHERE (kind, tag) IN (SELECT kind, previous FROM tag_changes);
COMMIT;
SQL
)

format_traffic_bytes() {
  local bytes="${1:-0}" divisor unit whole decimal
  [[ "$bytes" =~ ^[0-9]+$ ]] || bytes=0
  if ((bytes < 1024)); then printf '%s B' "$bytes"; return; fi
  if ((bytes < 1024 * 1024)); then divisor=1024; unit="KiB"
  elif ((bytes < 1024 * 1024 * 1024)); then divisor=$((1024 * 1024)); unit="MiB"
  elif ((bytes < 1024 * 1024 * 1024 * 1024)); then divisor=$((1024 * 1024 * 1024)); unit="GiB"
  else divisor=$((1024 * 1024 * 1024 * 1024)); unit="TiB"
  fi
  whole=$((bytes / divisor))
  decimal=$((((bytes % divisor) * 10 + divisor / 2) / divisor))
  ((decimal >= 10)) && { ((whole+=1)); decimal=0; }
  printf '%s.%s %s' "$whole" "$decimal" "$unit"
}

service_process_ids() {
  local unit="$1" group main base
  main="$(systemctl show "$unit" -p MainPID --value 2>/dev/null || true)"
  [[ "$main" =~ ^[1-9][0-9]*$ ]] && printf '%s\n' "$main"
  group="$(systemctl show "$unit" -p ControlGroup --value 2>/dev/null || true)"
  # 不读取根 cgroup, 避免将整台 VPS 或其他服务统计为项目进程.
  [[ "$group" == /* && "$group" != / && "$group" != *..* ]] || return 0
  for base in "${CGROUP_ROOT:-/sys/fs/cgroup}" "${CGROUP_ROOT:-/sys/fs/cgroup}/systemd"; do
    [[ -d "$base$group" ]] || continue
    find "$base$group" -type f -name cgroup.procs -exec cat {} + 2>/dev/null || true
  done
}
traffic_timer_status() {
  if traffic_timer_running; then
    ui_printf '已启用 · 每分钟'
  else ui_printf '未启用 · 定时器已停止'; fi
}
runtime_memory_usage() {
  local unit roots pids pid rss status_key status_value total=0 readable=0 incomplete=0 proc="${PROC_ROOT:-/proc}"
  roots="$({
    printf '%s\n' "$$"
    for unit in nginx "$CORE_SERVICE" "$ARGO_SERVICE" "$TRAFFIC_SERVICE" warp-svc; do
      service_process_ids "$unit"
    done
  } | awk '/^[1-9][0-9]*$/ && !seen[$0]++')"
  # MainPID 回退也覆盖 Nginx worker, 采集器及管理脚本的子进程.
  pids="$(ps -eo pid=,ppid= 2>/dev/null | awk -v roots="$roots" '
    BEGIN {n=split(roots,a,"\n"); for(i=1;i<=n;i++) seen[a[i]]=1}
    {parent[$1]=$2}
    END {
      changed=1
      while(changed) {changed=0; for(p in parent) if(!seen[p] && seen[parent[p]]) {seen[p]=1; changed=1}}
      for(p in seen) if(seen[p] && p ~ /^[1-9][0-9]*$/) print p
    }' | sort -nu)"
  while IFS= read -r pid; do
    [[ -n "$pid" && -d "$proc/$pid" ]] || continue
    rss=""
    if [[ -r "$proc/$pid/status" ]]; then
      while read -r status_key status_value _; do
        [[ "$status_key" == VmRSS: ]] || continue
        rss="$status_value"
        break
      done <"$proc/$pid/status" 2>/dev/null || true
    fi
    if [[ "$rss" =~ ^[0-9]+$ ]]; then
      total=$((total + 10#$rss)); readable=$((readable + 1))
    else incomplete=1; fi
  done <<<"$pids"
  ((readable)) || { ui_printf '未知 · 进程内存不可读'; return; }
  format_traffic_bytes "$((total * 1024))"
  ((incomplete == 0)) || ui_printf ' · 部分进程不可读'
}

show_public_ips() {
  local family details ip country asn isp
  detect_public_ips
  for family in 4 6; do
    if details="$(public_ip_details "$family")"; then
      IFS='|' read -r ip country asn isp <<<"$details"
      ip_value "VPS IPv$family" "$ip · $country · $asn · $isp"
    else
      ip_value "VPS IPv$family" "$(public_ip_missing "$family")"
    fi
  done
}

show_traffic_summary() {
  local samples uplink downlink
  [[ -r "$TRAFFIC_DB" ]] || return 0
  samples="$(sqlite3 -batch -readonly "$TRAFFIC_DB" \
    "SELECT COALESCE(SUM(uplink),0), COALESCE(SUM(downlink),0) FROM totals WHERE kind='inbound';" 2>/dev/null)" ||
    { key_value "全局流量" "暂不可读取"; return 0; }
  IFS='|' read -r uplink downlink <<<"$samples"
  key_value "全局流量" "↑ $(format_traffic_bytes "$uplink") · ↓ $(format_traffic_bytes "$downlink")"
}

traffic_table_header() {
  printf '  %s' "$C_BRIGHT_CYAN"
  pad_right "$(ui_text 标签)" 14
  printf '  '; pad_left "$(ui_text 上传)" 12
  printf '  '; pad_left "$(ui_text 下载)" 12
  printf '  '; pad_left "$(ui_text 合计)" 12
  printf '%s\n' "$C_RESET"
}

traffic_table_row() {
  local label up down total
  label="$(pad_right "$1" 14)"; up="$(format_traffic_bytes "$2")"
  down="$(format_traffic_bytes "$3")"; total="$(format_traffic_bytes "$(($2 + $3))")"
  printf '  %s%s%s  %s' "$C_BRIGHT_MAGENTA" "$label" "$C_RESET" "$C_BRIGHT_WHITE"
  pad_left "$up" 12; printf '  '; pad_left "$down" 12; printf '  '; pad_left "$total" 12
  printf '%s\n' "$C_RESET"
}

show_traffic_tables() {
  local tag protocol path port socks values up down found=0 current_tags="" history
  traffic_table_header
  while read_node tag protocol path port socks; do
    current_tags+="${current_tags:+,}'${tag}'"
    values="$(sqlite3 -separator '|' "$TRAFFIC_DB" \
      "SELECT uplink,downlink FROM totals WHERE kind='inbound' AND tag='${tag}';")"
    [[ -n "$values" ]] || values="0|0"
    IFS='|' read -r up down <<<"$values"
    traffic_table_row "$tag" "$up" "$down"
  done <"$NODES_CONFIG"

  history="$(sqlite3 -separator '|' "$TRAFFIC_DB" \
    "SELECT tag,uplink,downlink FROM totals WHERE kind='inbound' AND tag NOT IN (${current_tags}) ORDER BY tag;")"
  if [[ -n "$history" ]]; then
    section "历史节点"
    traffic_table_header
    while IFS='|' read -r tag up down; do
      traffic_table_row "$tag" "$up" "$down"
    done <<<"$history"
  fi

  section "出站统计"
  traffic_table_header
  while IFS='|' read -r tag up down; do
    found=1
    traffic_table_row "$tag" "$up" "$down"
  done < <(sqlite3 -separator '|' "$TRAFFIC_DB" \
    "SELECT tag,uplink,downlink FROM totals WHERE kind='outbound' ORDER BY CASE tag WHEN 'direct' THEN 0 WHEN 'warp' THEN 1 ELSE 2 END, tag;")
  ((found)) || traffic_table_row "$(ui_text 暂无数据)" 0 0
}

traffic_statistics_menu() {
  local choice answer collected last_collect reset_at collect_error
  require_root
  [[ -f "$ENV_FILE" && -f "$NODES_CONFIG" ]] || die "${PROJECT_NAME} 尚未安装."
  command -v sqlite3 >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 ||
    die "缺少 jq 或 sqlite3, 请执行项目安装更新依赖."
  ensure_traffic_timer_running || true
  load_env
  validate_nodes_config
  ensure_traffic_database || die "无法初始化流量数据库."
  collected=1
  traffic_collect || collected=0
  last_collect="$(sqlite3 "$TRAFFIC_DB" "SELECT value FROM meta WHERE key='last_collect_at';")"
  reset_at="$(sqlite3 "$TRAFFIC_DB" "SELECT value FROM meta WHERE key='reset_at';")"
  [[ -n "$reset_at" ]] || reset_at="$(sqlite3 "$TRAFFIC_DB" "SELECT value FROM meta WHERE key='started_at';")"
  brand "${PROJECT_NAME} · 流量统计" back
  subsection "统计状态"
  state_value "定时采集" "$(traffic_timer_status)"
  key_value "统计起点" "${reset_at:-未知}"
  key_value "最近采集" "${last_collect:-尚未采集}"
  ((collected)) || yellow "Xray Stats API 暂不可读 · 当前显示 SQLite 累计值"
  if ((!collected)) && [[ -s "$TRAFFIC_ERROR_FILE" ]]; then
    collect_error="$(head -n 1 "$TRAFFIC_ERROR_FILE")"
    key_value "原因" "$collect_error"
  fi
  subsection "全局统计"
  show_traffic_summary
  section "入站统计"
  show_traffic_tables
  section "统计操作"
  menu_item 1 "刷新统计"
  menu_item 2 "重置统计"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
    1)
      traffic_collect || die "流量统计刷新失败 · 请运行 ${COMMAND_NAME} -x 检查"
      green "流量统计已刷新."
      ;;
    2)
      read_input "确认重置全部历史流量? [y/N]: " answer
      is_confirmed "$answer" || { yellow "已取消重置 · 统计数据未变更"; return 0; }
      traffic_reset
      green "流量统计已重置"
      ;;
    *) die "无效选项: ${choice:-空}(请输入 0, 1 或 2)" ;;
  esac
}

# Keep the generic URI for clients without a protocol-specific encoding.
write_client_links() {
  local uri_server="$1" client_port="$2"
  local tag protocol path port socks raw auth cipher rocket="" throne="" v2=""
  while read_node tag protocol path port socks; do
    IFS= read -r raw <&3 || return 1
    case "$protocol" in
      vless|vmess)
        cipher=auto
        [[ "$protocol" != vmess ]] || cipher=aes-128-gcm
        auth="$(printf '%s:%s@%s:%s' "$cipher" "$UUID" "$uri_server" "$client_port" | base64 -w0)" || return 1
        rocket+="$protocol://$auth?remarks=$tag&obfsParam=$ARGO_DOMAIN&path=$path?ed=2560&obfs=websocket&tls=1&peer=$ARGO_DOMAIN&alterId=0" ;;
      trojan)
        rocket+="trojan://$UUID@$uri_server:$client_port?peer=$ARGO_DOMAIN&plugin=obfs-local;obfs=websocket;obfs-host=$ARGO_DOMAIN;obfs-uri=$path?ed=2560#$tag" ;;
      *) rocket+="$raw" ;;
    esac
    rocket+=$'\n'
    case "$protocol" in
      vless|vmess)
        [[ "$protocol" != vless ]] || cipher=none
        throne+="$protocol://$UUID@$uri_server:$client_port?encryption=$cipher&security=tls&fp=$CLIENT_FINGERPRINT&sni=$ARGO_DOMAIN&type=ws&host=$ARGO_DOMAIN&path=$path&max_early_data=2560&early_data_header_name=Sec-WebSocket-Protocol&packetEncoding=xudp#$tag" ;;
      *) throne+="$raw" ;;
    esac
    if [[ "$protocol" == shadowsocks ]]; then
      auth="$(printf '{"ConfigType":3,"ConfigVersion":4,"Remarks":"%s","Address":"%s","Port":%s,"Password":"%s","Network":"ws","StreamSecurity":"tls","AllowInsecure":"false","Sni":"%s","Fingerprint":"%s","ProtoExtraObj":{"SsMethod":"%s"},"TransportExtraObj":{"Host":"%s","Path":"%s"}}' \
        "$tag" "$SERVER" "$client_port" "$UUID" "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$SHADOWSOCKS_METHOD" "$ARGO_DOMAIN" "$path" | base64 -w0 | tr '+/' '-_' | tr -d '=')" || return 1
      v2+="v2rayn://shadowsocks/$auth"
    else
      v2+="$raw"
    fi
    throne+=$'\n'
    v2+=$'\n'
  done <"$NODES_CONFIG" 3<"$NODES_FILE"
  printf '%s' "$rocket" | base64 -w0 >"$SUBSCRIPTION_DIR/subscription.shadowrocket" || return 1
  printf '%s' "$throne" | base64 -w0 >"$SUBSCRIPTION_DIR/subscription.throne" || return 1
  printf '%s' "$v2" | base64 -w0 >"$SUBSCRIPTION_DIR/subscription.v2rayn" || return 1
}

generate_nodes() (
  local vmess_json vmess_link tag protocol path port socks encoded_path vmess_path first uri_server node_udp node_network
  local ss_credential
  local clash_early_data sing_box_early_data clash_group=PROXY
  # TLS clients may select stream-up in auto mode, while the origin uses HTTP/1.1.
  local xhttp_client_mode=packet-up
  ensure_nodes_config || return 1
  validate_environment || return 1
  validate_nodes_config || return 1
  # Keep the current files readable until all new formats are complete.
  local published="$SUBSCRIPTION_DIR" links="$NODES_FILE" count=0 ws_count=0
  umask 077
  local build_dir
  build_dir="$(mktemp -d "$published/.build.XXXXXX")" || return 1
  trap 'rm -rf -- "$build_dir"' EXIT
  SUBSCRIPTION_DIR="$build_dir"
  NODES_FILE="$SUBSCRIPTION_DIR/.nodes"
  SUB_FILE="$SUBSCRIPTION_DIR/subscription.txt"
  SUB_BASE64_FILE="$SUBSCRIPTION_DIR/subscription.base64"
  SUB_CLASH_FILE="$SUBSCRIPTION_DIR/subscription.clash.yaml"
  SUB_SING_BOX_FILE="$SUBSCRIPTION_DIR/subscription.sing-box.json"
  uri_server="$SERVER"
  [[ "$uri_server" == *:* ]] && uri_server="[${uri_server}]"
  clash_early_data=', max-early-data: 2560, early-data-header-name: Sec-WebSocket-Protocol'
  sing_box_early_data=',"max_early_data":2560,"early_data_header_name":"Sec-WebSocket-Protocol"'
  local client_port=$((10#$SERVER_PORT))
  : >"$NODES_FILE" || return 1
  while read_node tag protocol path port socks; do
    ((++count))
    [[ "$protocol" == vless-xhttp ]] || ((++ws_count))
    [[ "$tag" != PROXY ]] || clash_group=AGX:PROXY
    encoded_path="%2F${path#/}"
    vmess_path="$path"
    case "$protocol" in
      vless) printf 'vless://%s@%s:%s?encryption=none&security=tls&sni=%s&fp=%s&insecure=0&allowInsecure=0&type=ws&host=%s&path=%s&packetEncoding=xudp#%s\n' \
        "$UUID" "$uri_server" "$client_port" "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$ARGO_DOMAIN" "${encoded_path}%3Fed%3D2560" "$tag" >>"$NODES_FILE" ;;
      trojan) printf 'trojan://%s@%s:%s?security=tls&sni=%s&fp=%s&insecure=0&allowInsecure=0&type=ws&host=%s&path=%s#%s\n' \
        "$UUID" "$uri_server" "$client_port" "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$ARGO_DOMAIN" "${encoded_path}%3Fed%3D2560" "$tag" >>"$NODES_FILE" ;;
      vmess)
        vmess_path+="?ed=2560"
        vmess_json="{\"v\":\"2\",\"ps\":\"${tag}\",\"add\":\"${SERVER}\",\"port\":\"${client_port}\",\"id\":\"${UUID}\",\"aid\":\"0\",\"scy\":\"aes-128-gcm\",\"net\":\"ws\",\"type\":\"none\",\"host\":\"${ARGO_DOMAIN}\",\"path\":\"${vmess_path}\",\"tls\":\"tls\",\"sni\":\"${ARGO_DOMAIN}\",\"fp\":\"${CLIENT_FINGERPRINT}\",\"alpn\":\"\",\"packetEncoding\":\"xudp\"}"
        vmess_link="$(printf '%s' "$vmess_json" | base64 -w 0)"
        printf 'vmess://%s\n' "$vmess_link" >>"$NODES_FILE" ;;
      vless-xhttp) printf 'vless://%s@%s:%s?encryption=none&security=tls&sni=%s&fp=%s&alpn=h2%%2Chttp%%2F1.1&type=xhttp&host=%s&path=%s&mode=%s#%s\n' \
        "$UUID" "$uri_server" "$client_port" "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$ARGO_DOMAIN" "$encoded_path" "$xhttp_client_mode" "$tag" >>"$NODES_FILE" ;;
      shadowsocks)
        ss_credential="$(printf '%s:%s' "$SHADOWSOCKS_METHOD" "$UUID" | base64 -w 0)"
        printf 'ss://%s@%s:%s?plugin=v2ray-plugin%%3Bmux%%3D0%%3Bmode%%3Dwebsocket%%3Bhost%%3D%s%%3Bpath%%3D%s%%3Btls%%3Dtrue%%3Bservername%%3D%s%%3Bskip-cert-verify%%3Dfalse#%s\n' \
          "$ss_credential" "$uri_server" "$client_port" "$ARGO_DOMAIN" "$encoded_path" "$ARGO_DOMAIN" "$tag" >>"$NODES_FILE"
        ;;
    esac
  done <"$NODES_CONFIG"
  ((count > 0)) && [[ "$(wc -l <"$NODES_FILE")" == "$count" ]] || return 1
  chmod 600 "$NODES_FILE" || return 1
  install -m 644 "$NODES_FILE" "$SUB_FILE" || return 1
  base64 -w 0 "$NODES_FILE" >"$SUB_BASE64_FILE" || return 1
  write_client_links "$uri_server" "$client_port" || return 1
  generate_subscription_qr || return 1
  local ipv6=true strategy=prefer_ipv4
  case "${OUTBOUND_IP_FAMILY:-auto}" in
    ipv4) ipv6=false; strategy=ipv4_only ;;
    ipv6) strategy=prefer_ipv6 ;;
  esac
  # An IPv6 entry still needs transport even when client DNS suppresses AAAA.
  local transport_ipv6=$ipv6
  [[ "$SERVER" != *:* ]] || transport_ipv6=true
  cat >"$SUB_CLASH_FILE" <<EOF || return 1
mixed-port: 7890
allow-lan: false
mode: rule
ipv6: $transport_ipv6
tun:
  enable: false
  auto-route: true
  auto-detect-interface: true
  strict-route: true
  dns-hijack: [any:53, tcp://any:53]
dns:
  enable: true
  ipv6: $ipv6
  respect-rules: true
  enhanced-mode: fake-ip
  fake-ip-range6: fc00::/18
  fake-ip-filter: ["+.lan", "+.local", "localhost", "rule-set:ads"]
  default-nameserver: ["https://223.5.5.5/dns-query"]
  proxy-server-nameserver: &domestic ["https://1.12.12.12/dns-query#DIRECT", "https://223.5.5.5/dns-query#DIRECT"]
  direct-nameserver: *domestic
  nameserver-policy:
    "rule-set:ads": "rcode://success"
    "rule-set:cn": *domestic
  nameserver: ["https://8.8.8.8/dns-query#${clash_group}", "https://1.1.1.1/dns-query#${clash_group}"]
proxies:
EOF
  while read_node tag protocol path port socks; do
    node_udp=true
    [[ "$socks" != http://* ]] || node_udp=false
    case "$protocol" in
      vless) printf '  - {name: "%s", type: vless, server: "%s", port: %s, uuid: %s, encryption: none, udp: %s, packet-encoding: xudp, tls: true, servername: %s, client-fingerprint: %s, alpn: [http/1.1], skip-cert-verify: false, network: ws, ws-opts: {path: "%s", headers: {Host: %s}%s}}\n' \
        "$tag" "$SERVER" "$client_port" "$UUID" "$node_udp" "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$path" "$ARGO_DOMAIN" "$clash_early_data" ;;
      vmess) printf '  - {name: "%s", type: vmess, server: "%s", port: %s, uuid: %s, alterId: 0, cipher: aes-128-gcm, udp: %s, packet-encoding: xudp, tls: true, servername: %s, client-fingerprint: %s, alpn: [http/1.1], skip-cert-verify: false, network: ws, ws-opts: {path: "%s", headers: {Host: %s}%s}}\n' \
        "$tag" "$SERVER" "$client_port" "$UUID" "$node_udp" "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$path" "$ARGO_DOMAIN" "$clash_early_data" ;;
      trojan) printf '  - {name: "%s", type: trojan, server: "%s", port: %s, password: %s, udp: %s, tls: true, sni: %s, client-fingerprint: %s, alpn: [http/1.1], skip-cert-verify: false, network: ws, ws-opts: {path: "%s", headers: {Host: %s}%s}}\n' \
        "$tag" "$SERVER" "$client_port" "$UUID" "$node_udp" "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$path" "$ARGO_DOMAIN" "$clash_early_data" ;;
      vless-xhttp) printf '  - {name: "%s", type: vless, server: "%s", port: %s, uuid: %s, udp: %s, tls: true, network: xhttp, alpn: [h2, http/1.1], servername: %s, client-fingerprint: %s, encryption: "", xhttp-opts: {path: "%s", host: %s, mode: %s}}\n' \
        "$tag" "$SERVER" "$client_port" "$UUID" "$node_udp" "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$path" "$ARGO_DOMAIN" "$xhttp_client_mode" ;;
      shadowsocks) printf '  - {name: "%s", type: ss, server: "%s", port: %s, cipher: %s, password: %s, udp: false, plugin: v2ray-plugin, plugin-opts: {mux: false, mode: websocket, host: %s, path: "%s", tls: true, servername: %s, skip-cert-verify: false}}\n' \
        "$tag" "$SERVER" "$client_port" "$SHADOWSOCKS_METHOD" "$UUID" "$ARGO_DOMAIN" "$path" "$ARGO_DOMAIN" ;;
    esac
  done <"$NODES_CONFIG" >>"$SUB_CLASH_FILE"
  printf 'proxy-groups:\n  - name: "%s"\n    type: select\n    proxies:\n' "$clash_group" >>"$SUB_CLASH_FILE"
  while read_node tag protocol path port socks; do
    printf '      - "%s"\n' "$tag"
  done <"$NODES_CONFIG" >>"$SUB_CLASH_FILE"
  cat >>"$SUB_CLASH_FILE" <<EOF || return 1
rule-providers:
  ads: {type: http, behavior: domain, format: mrs, interval: 86400, url: https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@meta/geo/geosite/category-ads-all.mrs}
  cn: {type: http, behavior: domain, format: mrs, interval: 86400, url: https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@meta/geo/geosite/cn.mrs}
  cnip: {type: http, behavior: ipcidr, format: mrs, interval: 86400, url: https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@meta/geo/geoip/cn.mrs}
rules:
  - DOMAIN-SUFFIX,lan,DIRECT
  - DOMAIN-SUFFIX,local,DIRECT
  - DOMAIN,localhost,DIRECT
  - RULE-SET,ads,REJECT
  - RULE-SET,cn,DIRECT
  - IP-CIDR,0.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,10.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,172.16.0.0/12,DIRECT,no-resolve
  - IP-CIDR,192.168.0.0/16,DIRECT,no-resolve
  - IP-CIDR,127.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,169.254.0.0/16,DIRECT,no-resolve
  - IP-CIDR6,::1/128,DIRECT,no-resolve
  - IP-CIDR6,fc00::/7,DIRECT,no-resolve
  - IP-CIDR6,fe80::/10,DIRECT,no-resolve
  - RULE-SET,cnip,DIRECT,no-resolve
  - MATCH,$clash_group
EOF

  [[ "$(grep -c '^  - {name:' "$SUB_CLASH_FILE")" == "$count" ]] || return 1
  printf '{"outbounds":[' >"$SUB_SING_BOX_FILE"
  first=1
  while read_node tag protocol path port socks; do
    [[ "$protocol" == "vless-xhttp" ]] && continue
    node_network=""
    [[ "$socks" != http://* ]] || node_network=',"network":"tcp"'
    ((first)) || printf ',' >>"$SUB_SING_BOX_FILE"; first=0
    case "$protocol" in
      shadowsocks)
        printf '{"type":"shadowsocks","tag":"%s","server":"%s","server_port":%s,"method":"%s","password":"%s","network":"tcp","plugin":"v2ray-plugin","plugin_opts":"mux=0;mode=websocket;host=%s;path=%s;tls=true;servername=%s;skip-cert-verify=false"}' \
          "$tag" "$SERVER" "$client_port" "$SHADOWSOCKS_METHOD" "$UUID" \
          "$ARGO_DOMAIN" "$path" "$ARGO_DOMAIN" >>"$SUB_SING_BOX_FILE"
        ;;
      *)
        printf '{"type":"%s","tag":"%s","server":"%s","server_port":%s,' \
          "$protocol" "$tag" "$SERVER" "$client_port" >>"$SUB_SING_BOX_FILE"
        case "$protocol" in
          trojan) printf '"password":"%s",' "$UUID" >>"$SUB_SING_BOX_FILE" ;;
          vmess) printf '"uuid":"%s","security":"aes-128-gcm","alter_id":0,"packet_encoding":"xudp",' "$UUID" >>"$SUB_SING_BOX_FILE" ;;
          vless) printf '"uuid":"%s","flow":"","packet_encoding":"xudp",' "$UUID" >>"$SUB_SING_BOX_FILE" ;;
        esac
        printf '%s' "${node_network:+${node_network#,},}" >>"$SUB_SING_BOX_FILE"
        printf '"tls":{"enabled":true,"server_name":"%s","insecure":false,"utls":{"enabled":true,"fingerprint":"%s"}},"transport":{"type":"ws","path":"%s","headers":{"Host":"%s"}%s}}' \
          "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$path" "$ARGO_DOMAIN" "$sing_box_early_data" >>"$SUB_SING_BOX_FILE"
        ;;
    esac
  done <"$NODES_CONFIG"
  printf ']}\n' >>"$SUB_SING_BOX_FILE"
  jq -e '.outbounds | type == "array"' "$SUB_SING_BOX_FILE" >/dev/null || return 1
  if grep -Fq '|shadowsocks|' "$NODES_CONFIG"; then
    grep -Fq 'v2ray-plugin%3Bmux%3D0%3Bmode%3Dwebsocket' "$NODES_FILE" ||
      die "Shadowsocks 原始订阅缺少 mux=0."
    grep -Fq 'plugin-opts: {mux: false,' "$SUB_CLASH_FILE" ||
      die "Shadowsocks Clash 订阅缺少 mux=false."
    grep -Fq '"plugin_opts":"mux=0;mode=websocket;' "$SUB_SING_BOX_FILE" ||
      die "Shadowsocks Sing-box 订阅缺少 mux=0."
  fi
  local pretty_temp
  pretty_temp="$SUBSCRIPTION_DIR/.client.json"
  if ! jq --indent 2 --argjson expected "$ws_count" --arg strategy "$strategy" '
    if (.outbounds | length) != $expected then error("Incomplete subscription") else . end |
    .outbounds as $nodes | ($nodes | map(.tag)) as $tags |
    if ($tags | length) == 0 then . else
    (if $tags | index("PROXY") then "AGX:PROXY" else "PROXY" end) as $proxy |
    (if $tags | index("AUTO") then "AGX:AUTO" else "AUTO" end) as $auto |
    (if $tags | index("DIRECT") then "AGX:DIRECT" else "DIRECT" end) as $direct |
    {
      log: {level: "warn", timestamp: true},
      ntp: {enabled: true, server: "time.cloudflare.com", server_port: 123, interval: "30m", domain_resolver: "local"},
      experimental: {cache_file: {enabled: true}},
      dns: {
        servers: [
          {type: "local", tag: "lan"},
          {type: "https", tag: "local", server: "223.5.5.5", path: "/dns-query"},
          {type: "https", tag: "remote", server: "1.1.1.1", path: "/dns-query", detour: $proxy},
          {type: "fakeip", tag: "fake", inet4_range: "198.18.0.0/15", inet6_range: "fc00::/18"}
        ],
        rules: [
          {rule_set: "ads", action: "reject"},
          {domain_suffix: ["local", "lan", "localhost"], action: "route", server: "lan"},
          {rule_set: "cn", action: "route", server: "local"},
          {query_type: ["A", "AAAA"], action: "route", server: "fake"}
        ],
        final: "remote", strategy: $strategy
      },
      inbounds: [{type: "tun", tag: "tun-in", address: (["172.19.0.1/30"] + (if $strategy == "ipv4_only" then [] else ["fdfe:dcba:9876::1/126"] end)), mtu: 1500, auto_route: true, strict_route: true, stack: "mixed"}],
      outbounds: ($nodes + [
        {type: "selector", tag: $proxy, outbounds: ([$auto] + $tags + [$direct]), default: $tags[0], interrupt_exist_connections: true},
        {type: "urltest", tag: $auto, outbounds: $tags, url: "https://www.gstatic.com/generate_204", interval: "3m", tolerance: 50},
        {type: "direct", tag: $direct}
      ]),
      route: {
        auto_detect_interface: true, default_domain_resolver: "local",
        rule_set: ([
          ["ads", "geosite/category-ads-all"], ["cn", "geosite/cn"], ["cnip", "geoip/cn"]
        ] | map({type: "remote", tag: .[0], format: "binary", update_interval: "1d",
          url: ("https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@sing/geo/" + .[1] + ".srs")})),
        rules: [
          {port: 53, action: "hijack-dns"},
          {action: "sniff"},
          {protocol: "dns", action: "hijack-dns"},
          {rule_set: "ads", action: "reject"},
          {domain_suffix: ["local", "lan", "localhost"], action: "route", outbound: $direct},
          {rule_set: "cn", action: "route", outbound: $direct},
          {ip_is_private: true, action: "route", outbound: $direct},
          {rule_set: "cnip", action: "route", outbound: $direct}
        ], final: $proxy
      }
    } end
  ' "$SUB_SING_BOX_FILE" >"$pretty_temp"; then
    rm -f "$pretty_temp"
    return 1
  fi
  mv -f "$pretty_temp" "$SUB_SING_BOX_FILE" || return 1
  chmod 644 "$SUBSCRIPTION_DIR"/subscription.* || return 1
  write_subscription_panel || return 1
  mv -fT -- "$NODES_FILE" "$links" || return 1
  mv -f -- "$SUBSCRIPTION_DIR"/* "$published/"
)

create_local_command() {
  local source_script="${1:-$0}"
  assert_command_names_available
  install -m 755 "$source_script" "${LOCAL_SCRIPT}.new"
  mv -f "${LOCAL_SCRIPT}.new" "$LOCAL_SCRIPT"
  ln -sfn "$LOCAL_SCRIPT" "/usr/local/bin/${COMMAND_NAME}"
  ln -sfn "$LOCAL_SCRIPT" "/usr/local/bin/${COMMAND_NAME_UPPER}"
}

core_listeners_ready() {
  local pid ports
  pid="$(systemctl show "$CORE_SERVICE" -p MainPID --value 2>/dev/null)" || return 1
  [[ "$pid" =~ ^[1-9][0-9]*$ && -s "$NODES_CONFIG" ]] || return 1
  if [[ -n "${rollback_ports:-}" ]]; then
    ports="$rollback_ports"
  else
    ports="$(awk -F'|' '{print $4+0}' "$NODES_CONFIG")" || return 1
    ports="$XRAY_STATS_PORT"$'\n'"$ports"
  fi
  # A Type=simple service can become active before it opens its listeners.
  ss -Hltnp | awk -v pid="pid=${pid}," -v ports="$ports" '
    BEGIN { split(ports, lines, "\n"); for (i in lines) remaining[lines[i]]=1 }
    index($0,pid) { count=split($4,address,":"); delete remaining[address[count]] }
    END { exit(length(remaining) != 0) }
  '
}

service_ready() {
  local service="$1" active_since
  systemctl is-active --quiet "$service" || return 1
  case "$service" in
    "$CORE_SERVICE") core_listeners_ready ;;
    "$ARGO_SERVICE")
      active_since="$(systemctl show "$service" -p ActiveEnterTimestamp --value 2>/dev/null)" || return 1
      [[ -n "$active_since" ]] && journalctl -u "$service" --since "$active_since" -n 50 --no-pager -o cat 2>/dev/null |
        grep -F 'Registered tunnel connection' >/dev/null ;;
    *) return 0 ;;
  esac
}

wait_for_services() {
  local attempt service ready
  local services=("$@")
  ((${#services[@]})) || services=(nginx "$CORE_SERVICE" "$ARGO_SERVICE")
  for attempt in {1..20}; do
    ready=1
    for service in "${services[@]}"; do
      service_ready "$service" || ready=0
    done
    [[ "$ready" -eq 1 ]] && return 0
    sleep 1
  done
  return 1
}

reload_origin() {
  local attempt
  if systemctl is-active --quiet nginx; then
    systemctl reload nginx || return 1
  else
    systemctl start nginx || return 1
  fi
  # systemd may return before Nginx workers serve the updated subscription path.
  for attempt in {1..20}; do
    curl -fsS --noproxy '*' --head --max-time 1 -o /dev/null \
      -H "Host: ${ARGO_DOMAIN}" "http://127.0.0.1:$((10#$ORIGIN_PORT))/${UUID}/raw" >/dev/null 2>&1 && return 0
    sleep 0.25
  done
  red "Nginx 回源尚未提供当前订阅."
  return 1
}

wait_for_origin_port_release() {
  local port="$1" attempt listeners
  for attempt in {1..20}; do
    listeners="$(ss -lntH "sport = :${port}")" || return 1
    [[ -n "$listeners" ]] || return 0
    sleep 0.25
  done
  red "旧回源端口仍在监听: ${port}"
  return 1
}

report_runtime_config_failure() {
  local service
  for service in "$@"; do
    systemctl is-active --quiet "$service" && continue
    red "${service}: 重启后未运行."
    systemctl --no-pager --full status "$service" 2>&1 | filter_journal_noise || true
    journalctl -u "$service" -n 20 --no-pager -o cat 2>/dev/null |
      filter_journal_noise || true
  done
}

health_check() {
  local errors=0 warnings=0 service bad_ports="" public_code public_headers curl_status port path tag protocol socks mode="${1:-full}"
  local edge_address="$SERVER"
  [[ "$edge_address" != *:* ]] || edge_address="[${edge_address}]"
  [[ "$mode" == diagnostic ]] || ensure_nodes_config
  if [[ "$mode" != ws ]]; then
    [[ "$mode" == diagnostic ]] || section "运行检查"
    for service in nginx "$CORE_SERVICE" "$ARGO_SERVICE"; do
      if service_ready "$service"; then
        green "$(service_label "$service") 运行正常."
      else
        red "$(service_label "$service") 未运行."
        if [[ "$mode" != diagnostic ]]; then
          systemctl --no-pager --full status "$service" 2>&1 | filter_journal_noise || true
          journalctl -u "$service" -n 20 --no-pager -o cat 2>/dev/null |
            filter_journal_noise || true
        fi
        ((errors+=1))
      fi
    done
    if traffic_timer_running; then
      green "流量统计定时器运行正常."
    else
      red "流量统计定时器未运行."
      ((errors+=1))
    fi
    if (traffic_collect); then
      green "Xray 流量统计已通过."
    else
      red "Xray 流量统计无效."
      ((errors+=1))
    fi
  fi

  while read -r port; do
    if ! ss -lntH "sport = :${port}" 2>/dev/null | grep -q .; then
      bad_ports+="${bad_ports:+ · }${port}"
    fi
  done < <(printf '%s\n' "$ORIGIN_PORT" "$XRAY_STATS_PORT"; if [[ -r "$NODES_CONFIG" ]]; then cut -d'|' -f4 "$NODES_CONFIG"; fi)

  if [[ -z "$bad_ports" ]]; then
    green "端口检测: 本地端口监听正常."
  else
    red "端口检测失败 · 未监听: ${bad_ports}"
    ((errors+=1))
  fi
  [[ "$mode" != ws ]] || section "传输检查"

  local transport_errors=0
  local probe_nodes="$NODES_CONFIG"
  [[ -r "$probe_nodes" ]] || probe_nodes=/dev/null
  while read_node tag protocol path port socks; do
    curl_status=0
    if [[ "$protocol" == "vless-xhttp" ]]; then
      # Bare OPTIONS is an XHTTP uplink request on newer Xray releases.
      public_headers="$(curl -sS --noproxy '*' --http1.1 --connect-timeout 5 --max-time 8 -X OPTIONS -D - -o /dev/null \
        --connect-to "${ARGO_DOMAIN}:${SERVER_PORT}:${edge_address}:${SERVER_PORT}" \
        -H "Origin: https://${ARGO_DOMAIN}:${SERVER_PORT}" \
        -H "Access-Control-Request-Method: POST" \
        "https://${ARGO_DOMAIN}:${SERVER_PORT}${path}/" 2>/dev/null)" || curl_status=$?
    else
      public_headers="$(curl -sS --noproxy '*' --http1.1 --connect-timeout 5 --max-time 8 -D - -o /dev/null \
        --connect-to "${ARGO_DOMAIN}:${SERVER_PORT}:${edge_address}:${SERVER_PORT}" \
        -H "Connection: Upgrade" -H "Upgrade: websocket" \
        -H "Sec-WebSocket-Version: 13" \
        -H "Sec-WebSocket-Key: SGVsbG9Xb3JsZDEyMzQ1Ng==" \
        "https://${ARGO_DOMAIN}:${SERVER_PORT}${path}" 2>/dev/null)" || curl_status=$?
    fi
    public_code="$(awk '/^HTTP/{code=$2} END{print code}' <<<"$public_headers")"
    if grep -qi '^cf-mitigated: *challenge' <<<"$public_headers"; then
      red "${path}: Cloudflare 人机挑战 (HTTP ${public_code:-403})"
      ((transport_errors+=1))
    elif [[ "$protocol" == "vless-xhttp" && "$curl_status" == 0 && "$public_code" == 200 ]] &&
      grep -qi '^x-padding:' <<<"$public_headers"; then
      green "${path} XHTTP OPTIONS 和 TLS 检查通过."
    elif [[ "$protocol" != "vless-xhttp" && "$public_code" == "101" ]] &&
      grep -qi '^sec-websocket-accept:' <<<"$public_headers"; then
      green "${path} WS and TLS 握手正常."
    elif [[ "$curl_status" == 60 || "$curl_status" == 51 ]]; then
      red "${path} TLS 证书验证失败."
      ((transport_errors+=1))
    elif [[ "$curl_status" -eq 28 && -z "$public_code" ]]; then
      if [[ "$mode" == diagnostic ]]; then
        yellow "${path} 公网传输探测超时."
        ((warnings+=1))
      else
        red "${path} 公网传输探测超时."
        ((transport_errors+=1))
      fi
    else
      red "${path}: 公网传输探测失败 (HTTP ${public_code:-000})"
      ((transport_errors+=1))
    fi
  done <"$probe_nodes"
  ((transport_errors == 0)) || yellow "请确认 Public Hostname 指向 http://127.0.0.1:${ORIGIN_PORT}, 并跳过全部代理路径的 Challenge/WAF."

  HEALTH_CHECK_ERRORS=$((errors + transport_errors))
  HEALTH_CHECK_WARNINGS="$warnings"
  ((HEALTH_CHECK_ERRORS == 0))
}

prompt_install_values() {
  local value endpoint
  brand "${PROJECT_NAME} · 安装配置" default
  subsection "配置输入"
  if [[ -n "$ARGO_TOKEN" ]]; then
    read_input "Argo Token [已配置]: " value
  else
    read_input "Argo Token [必填]: " value
  fi
  value="${value:-$ARGO_TOKEN}"
  valid_argo_token "$value" || die "Argo Token 无效 · Token 格式检查未通过"
  ARGO_TOKEN="$value"
  if [[ -n "$ARGO_DOMAIN" ]]; then
    read_input "Argo 域名 [${ARGO_DOMAIN}]: " value
  else
    read_input "Argo 域名 [必填]: " value
  fi
  ARGO_DOMAIN="${value:-$ARGO_DOMAIN}"
  [[ -n "$ARGO_DOMAIN" ]] || die "Argo 域名不能为空."
  valid_domain "$ARGO_DOMAIN" || die "Argo 域名无效 · 请输入有效域名"
  [[ -n "$UUID" ]] || UUID="$(cat /proc/sys/kernel/random/uuid 2>/dev/null || true)"
  [[ -n "$UUID" ]] || UUID="$(openssl rand -hex 16 | sed 's/^\(........\)\(....\)\(....\)\(....\)\(............\)$/\1-\2-\3-\4-\5/')"
  read_input "UUID [${UUID}]: " value
  UUID="${value:-$UUID}"
  [[ "${UUID,,}" =~ ^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$ ]] ||
    die "UUID 无效 · 请输入标准 8-4-4-4-12 UUID"
  read_input "优选入口 [${SERVER}:${SERVER_PORT}]: " endpoint
  endpoint="${endpoint:-${SERVER}:${SERVER_PORT}}"
  parse_endpoint "$endpoint"
  read_input "Argo 回源端口 [${ORIGIN_PORT}]: " value
  value="${value:-$ORIGIN_PORT}"
  valid_port "$value" || die "Argo 回源端口无效 · 端口范围必须为 1-65535"
  ORIGIN_PORT="$((10#$value))"
  validate_environment || die "安装配置无效."
}

check_fresh_install_ports() {
  local origin=$((10#$ORIGIN_PORT)) stats=$((XRAY_STATS_PORT)) port listeners
  ((origin <= 65530)) || die "回源端口过大, 无法分配五个默认节点端口."
  ((stats < origin || stats > origin + 5)) ||
    die "统计 API 端口与回源/节点端口重叠."
  for port in "$stats" "$origin" "$((origin+1))" "$((origin+2))" "$((origin+3))" "$((origin+4))" "$((origin+5))"; do
    listeners="$(ss -lntH "sport = :${port}")" || die "无法检查监听端口 ${port}."
    [[ -z "$listeners" ]] || die "端口 ${port} 已被占用, 请释放该端口或更改回源端口."
  done
}

parse_endpoint() {
  local endpoint="$1" host port
  if [[ "$endpoint" =~ ^\[([0-9A-Fa-f:]+)\]:([0-9]+)$ ]]; then
    host="${BASH_REMATCH[1]}"; port="${BASH_REMATCH[2]}"
  elif [[ "$endpoint" =~ ^([^:]+):([0-9]+)$ ]]; then
    host="${BASH_REMATCH[1]}"; port="${BASH_REMATCH[2]}"
  else
    die "优选入口格式必须为 域名/IP:端口 (IPv6 使用 [地址]:端口)."
  fi
  valid_endpoint_host "$host" || die "优选入口格式不正确."
  valid_port "$port" || die "端口必须是 1 到 65535."
  SERVER="$host"
  SERVER_PORT="$((10#$port))"
}

assert_service_names_available() {
  local unit marker
  for unit in "${CORE_SERVICE}.service" "${ARGO_SERVICE}.service" "${TRAFFIC_SERVICE}.service" "${TRAFFIC_TIMER}.timer"; do
    marker="/etc/systemd/system/${unit}"
    if [[ -e "$marker" ]] && ! grep -Eq "^Description=Argo-Xray " "$marker"; then
      die "检测到非本项目服务 ${unit}, 安装已停止, 未覆盖现有服务."
    fi
  done
}

assert_command_names_available() {
  local command_path target command
  for command in "$COMMAND_NAME" "$COMMAND_NAME_UPPER"; do
    command_path="/usr/local/bin/${command}"
    [[ -e "$command_path" || -L "$command_path" ]] || continue
    [[ -L "$command_path" ]] ||
      die "检测到非项目命令 ${command_path}, 拒绝覆盖."
    target="$(readlink -f "$command_path" 2>/dev/null || true)"
    case "$target" in
      "$LOCAL_SCRIPT") ;;
      *) die "检测到未知命令链接 ${command_path}，拒绝覆盖。" ;;
    esac
  done
}

wait_for_node_ports_free() {
  local attempt port busy
  for attempt in {1..10}; do
    busy=0
    while IFS='|' read -r _ _ _ port _; do
      ss -lntH "sport = :${port}" 2>/dev/null | grep -q . && busy=1
    done <"$NODES_CONFIG"
    ((busy == 0)) && return 0
    sleep 1
  done
  return 1
}

stop_orphan_project_listeners() {
  local port line pid exe found=0
  while IFS='|' read -r _ _ _ port _; do
    while IFS= read -r line; do
      pid="$(sed -n 's/.*pid=\([0-9]\+\).*/\1/p' <<<"$line")"
      [[ -n "$pid" ]] || continue
      exe="$(readlink -f "/proc/${pid}/exe" 2>/dev/null || true)"
      case "$exe" in
        "${BIN_DIR}/xray")
          kill "$pid" 2>/dev/null || true
          info "已停止遗留项目核心进程 PID ${pid} (端口 ${port})."
          found=1
          ;;
      esac
    done < <(ss -lntpH "sport = :${port}" 2>/dev/null || true)
  done <"$NODES_CONFIG"
  ((found == 0)) || sleep 1
}

report_node_port_owners() {
  local port
  while IFS='|' read -r _ _ _ port _; do
    ss -lntpH "sport = :${port}" 2>/dev/null || true
  done <"$NODES_CONFIG"
}

install_project() {
  local install_mode="${1:-local}" import_file="${2:-}" installer_source latest_installer
  local work_backup="" core_stage argo_stage file listeners
  require_root
  assert_command_names_available
  assert_service_names_available
  control_panel
  subsection "安装准备"
  if [[ "$install_mode" == "online" ]]; then
    (
      latest_installer="$(mktemp)" || exit 1
      trap 'rm -f -- "$latest_installer"' EXIT
      info "正在获取最新安装脚本..."
      fetch_latest_installer "$latest_installer" || exit 1
      bash "$latest_installer" -i --online-refreshed
    ) || return $?
    trap - EXIT
    return
  elif [[ "$install_mode" != "local" ]]; then
    die "未知安装模式: ${install_mode}"
  fi
  load_env
  local previous_origin=0
  if valid_port "$ORIGIN_PORT"; then previous_origin=$((10#$ORIGIN_PORT)); fi
  if [[ -n "$import_file" ]]; then
    load_config_file "$import_file"
    [[ -n "$UUID" ]] || UUID="$(cat /proc/sys/kernel/random/uuid)"
    validate_environment || die "安装配置无效."
  else
    prompt_install_values
  fi
  if [[ -f "$NODES_CONFIG" ]]; then
    validate_nodes_config
    if ((10#$ORIGIN_PORT != previous_origin)); then
      local origin_listeners
      origin_listeners="$(ss -lntH "sport = :$((10#$ORIGIN_PORT))")" ||
        die "无法检查监听端口 ${ORIGIN_PORT}."
      [[ -z "$origin_listeners" ]] || die "端口 ${ORIGIN_PORT} 已被占用, 请释放该端口或更改回源端口."
    fi
  fi
  detect_arch
  printf '\n'
  install_dependencies
  if [[ ! -f "$NODES_CONFIG" ]]; then
    check_fresh_install_ports
  else
    if [[ "$(jq -r '.api.listen // empty' "$XRAY_CONFIG" 2>/dev/null || true)" != "127.0.0.1:${XRAY_STATS_PORT}" ]]; then
      listeners="$(ss -lntH "sport = :${XRAY_STATS_PORT}")" || die "无法检查流量统计监听端口."
      [[ -z "$listeners" ]] ||
        die "流量统计所需的本地端口已被占用, 请释放后重试."
    fi
  fi
  installer_source="$(mktemp)"
  install -m 755 "$0" "$installer_source"
  install -d -m 755 "$WORK_DIR" "$BIN_DIR"
  ensure_project_layout
  install -d -m 700 "$BACKUP_DIR"
  for file in "$ENV_FILE" "$NODES_CONFIG" "$XRAY_CONFIG" "$NGINX_CONFIG" "$LOCAL_SCRIPT"; do
    if [[ -f "$file" ]]; then
      if [[ -z "$work_backup" ]]; then
        work_backup="${BACKUP_DIR}/config-previous"
        rm -rf "$work_backup"
        install -d -m 700 "$work_backup"
      fi
      cp -a "$file" "$work_backup/"
    fi
  done
  core_stage="$(mktemp)"; argo_stage="$(mktemp)"
  stage_xray "$(get_xray_version "$(local_xray_version || true)")" "$core_stage"
  stage_cloudflared "$(get_cloudflared_version "$(local_cloudflared_version || true)")" "$argo_stage"
  install -m 755 "$core_stage" "${BIN_DIR}/xray.new"
  install -m 755 "$argo_stage" "${BIN_DIR}/cloudflared.new"
  install -m 644 "${core_stage}.geosite" "${BIN_DIR}/geosite.dat.new"
  if [[ "$WARP_ENABLED" == 1 ]]; then
    ensure_nodes_config
    (
      BIN_DIR="$(mktemp -d)"
      trap 'rm -rf -- "$BIN_DIR"' EXIT
      install -m 644 "${core_stage}.geosite" "$BIN_DIR/geosite.dat"
      write_xray_config "$BIN_DIR/candidate.json" "$core_stage"
    ) || die "Xray 配置生成失败."
    configure_warp_proxy
  fi
  mv -f "${BIN_DIR}/xray.new" "${BIN_DIR}/xray"
  mv -f "${BIN_DIR}/geosite.dat.new" "${BIN_DIR}/geosite.dat"
  rm -f "${core_stage}.geosite"
  mv -f "${BIN_DIR}/cloudflared.new" "${BIN_DIR}/cloudflared"
  rm -f "$core_stage" "$argo_stage"
  printf 'project=%s\nversion=%s\n' "$PROJECT_CODE" "$VERSION" >"$MANAGED_FILE"
  save_env
  write_xray_config || die "Xray 配置生成失败."
  write_nginx_config
  generate_nodes
  write_services
  create_local_command "$installer_source"
  rm -f "$installer_source"
  systemctl daemon-reload
  systemctl enable nginx "$CORE_SERVICE" "$ARGO_SERVICE" "${TRAFFIC_TIMER}.timer"
  if systemctl is-active --quiet "$CORE_SERVICE"; then
    systemctl stop "$CORE_SERVICE"
  fi
  stop_orphan_project_listeners
  if ! wait_for_node_ports_free; then
    report_node_port_owners >&2
    die "节点端口仍被未知进程占用.为避免终止第三方服务, 安装已停止."
  fi
  reload_origin
  systemctl restart "$CORE_SERVICE" "$ARGO_SERVICE" "${TRAFFIC_TIMER}.timer"
  if ! wait_for_services; then
    yellow "服务尚未全部就绪, 正在检查启动状态."
  fi
  if health_check; then
    save_last_good || yellow "未能保存上次有效配置"
    green "${PROJECT_NAME} 安装完成, 服务检查通过."
  else
    yellow "安装已完成, 但服务检查未全部通过; 请修复后再使用节点."
  fi
  section "运行状态"
  state_value "Argo Tunnel" "$(service_status "$ARGO_SERVICE")"
  state_value "Xray Core" "$(service_status "$CORE_SERVICE")"
  state_value "WARP" "$(warp_status)"
  key_value "Argo 域名" "$ARGO_DOMAIN"
  endpoint_value "优选入口" "$SERVER" "$SERVER_PORT"
  key_value "Argo 回源" "127.0.0.1:${ORIGIN_PORT}"
  component_version_value
  key_value "节点文件" "$NODES_FILE"
  key_value "管理命令" "${COMMAND_NAME} / ${COMMAND_NAME_UPPER}"
  if ((10#$ORIGIN_PORT != previous_origin)); then
    yellow "请同步确认 Cloudflare Public Hostname Service 为 http://127.0.0.1:${ORIGIN_PORT}"
  fi
  show_subscription_nodes install
  printf '\n'
  trap - EXIT
}

install_menu() {
  local choice
  brand "${PROJECT_NAME} · 项目安装" back
  subsection "安装方式"
  menu_item 1 "本地安装"
  menu_item 2 "在线安装"
  menu_hint "在线安装会先获取并校验最新版本脚本, 再替换本地脚本."
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
    1) install_project local ;;
    2) install_project online ;;
    *) die "无效选项: ${choice:-空}(请输入 0, 1 或 2)" ;;
  esac
}

restore_subscription_file() {
  local previous="$1" target="$2" tmp
  cmp -s -- "$previous" "$target" && return 0
  tmp="$(mktemp "$SUBSCRIPTION_DIR/.restore.XXXXXX")" || return 1
  if install -m 644 "$previous" "$tmp" && mv -fT -- "$tmp" "$target"; then return 0; fi
  rm -f -- "$tmp"
  return 1
}

release_config_lock() {
  [[ -n "${CONFIG_LOCK_FD:-}" ]] || return 0
  exec {CONFIG_LOCK_FD}>&-
  unset CONFIG_LOCK_FD
}

begin_config_change() {
  local file
  [[ -z "${CONFIG_SNAPSHOT:-}" ]] || die "另一个配置操作正在运行."
  exec {CONFIG_LOCK_FD}>"$DATA_DIR/config.lock" || die "无法打开配置锁."
  flock -n "$CONFIG_LOCK_FD" || die "另一个配置操作正在运行."
  CONFIG_SNAPSHOT="$(mktemp -d)" || die "无法创建配置事务快照."
  CONFIG_SNAPSHOT_FILES=(
    "$ENV_FILE" "$NODES_CONFIG" "$XRAY_CONFIG" "$NGINX_CONFIG"
    "/etc/systemd/system/${CORE_SERVICE}.service" "/etc/systemd/system/${ARGO_SERVICE}.service"
    "/etc/systemd/system/${TRAFFIC_SERVICE}.service" "/etc/systemd/system/${TRAFFIC_TIMER}.timer"
    "$NODES_FILE" "$SUB_FILE" "$SUB_BASE64_FILE" "$SUBSCRIPTION_DIR"/subscription.{shadowrocket,throne,v2rayn} "$SUB_CLASH_FILE" "$SUB_SING_BOX_FILE"
    "$SUB_AUTO_QR_FILE" "$SUBSCRIPTION_DIR"/subscription.{raw,base64,clash,sing-box}.svg
    "$SUBSCRIPTION_DIR/index.html" "$SUBSCRIPTION_DIR/index.zh.html" "$SUBSCRIPTION_DIR/index.en.html"
    "$SUBSCRIPTION_DIR/logo-light.svg" "$SUBSCRIPTION_DIR/logo-dark.svg"
  )
  for file in "${CONFIG_SNAPSHOT_FILES[@]}"; do
    [[ -e "$file" || -L "$file" ]] || continue
    if ! cp -a -- "$file" "$CONFIG_SNAPSHOT/"; then
      rm -rf -- "$CONFIG_SNAPSHOT"
      die "无法创建配置事务快照: ${file}."
    fi
  done
}

xray_config_api() {
  timeout 10 "$BIN_DIR/xray" api "$1" --server="127.0.0.1:${XRAY_STATS_PORT}" "${@:2}"
}

config_maintenance() {
  local file
  ui_page "${PROJECT_NAME} · 配置维护" main
  menu_item 1 "重载配置"
  menu_item 2 "导入配置"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "
  case "$REPLY" in
    1) reapply_config ;;
    2)
      ui_page "${PROJECT_NAME} · 配置导入" none
      read_input "配置文件绝对路径: " file
      [[ -n "$file" ]] || die "配置文件路径不能为空."
      [[ "$file" == /* ]] || die "配置文件必须使用绝对路径."
      import_configuration "$file"
      ;;
    0) exit 0 ;;
    *) die "无效选项: ${REPLY}(请输入 0, 1 或 2)" ;;
  esac
}

reapply_config() {
  local manual_apply=1 previous_ports_list previous_core_ports old_proxy
  require_root
  [[ -f "$ENV_FILE" && -f "$NODES_CONFIG" && -s "$XRAY_CONFIG" && -s "$NGINX_CONFIG" ]] ||
    die "${PROJECT_NAME} 尚未安装."
  load_env || return 1
  validate_environment || return 1
  validate_nodes_config || return 1
  # Manual edits are candidates. Only generated files describe prior listeners.
  previous_ports_list="$(jq -er '.inbounds[].port' "$XRAY_CONFIG")" || return 1
  previous_core_ports="$previous_ports_list"$'\n'"$XRAY_STATS_PORT"
  previous_ports_list+=$'\n'"$(sed -nE 's/^ +listen 127\.0\.0\.1:([0-9]+);.*/\1/p' "$NGINX_CONFIG")"
  old_proxy="$(jq -r '.outbounds[] | select(.tag == "warp") | .settings.port' "$XRAY_CONFIG")" || return 1
  begin_config_change
  apply_runtime_config "配置已生效" auto
}

check_changed_listeners() {
  local snapshot="$1" port previous listeners
  local -A previous_ports=()
  [[ "$WARP_ENABLED" != 1 ]] || check_warp_proxy_port || return 1
  if [[ "${manual_apply:-0}" == 1 ]]; then
    previous="$previous_ports_list"
  else
    previous="$(
      ENV_FILE="$snapshot/${ENV_FILE##*/}"
      load_env
      valid_port "$ORIGIN_PORT" && printf '%s\n' "$((10#$ORIGIN_PORT))"
      if [[ -f "$snapshot/${NODES_CONFIG##*/}" ]]; then
        awk -F'|' '{print $4+0}' "$snapshot/${NODES_CONFIG##*/}"
      fi
    )" || return 1
  fi
  while IFS= read -r port; do
    [[ -z "$port" ]] || valid_port "$port" || return 1
    [[ -z "$port" ]] || previous_ports[$port]=1
  done <<<"$previous"
  while IFS= read -r port; do
    [[ ! -v 'previous_ports[$port]' ]] || continue
    listeners="$(ss -lntH "sport = :${port}")" || { red "无法检查监听端口 ${port}."; return 1; }
    [[ -z "$listeners" ]] || { red "配置所需的本地端口已被占用: ${port}"; return 1; }
  done < <(
    printf '%s\n' "$((10#$ORIGIN_PORT))"
    awk -F'|' '{print $4+0}' "$NODES_CONFIG"
  )
}

hot_reload_xray() {
  local old="$1" plan="$2"
  # Runtime API can update handlers and routing rules, but cannot change static core settings.
  jq -es 'map(del(.inbounds, .outbounds, .routing.rules)) | length == 2 and .[0] == .[1]' \
    "$old" "$XRAY_CONFIG" >/dev/null || return 1
  xray_config_api lsi --isOnlyTags=true >/dev/null || return 1
  xray_config_api lsrules >/dev/null || return 1
  jq -cs '
    .[0] as $old | .[1] as $new |
    def delta($key):
      ($old[$key] | INDEX(.tag)) as $before |
      ($new[$key] | INDEX(.tag)) as $after |
      {
        add: [$new[$key][] | select(. != $before[.tag])],
        replace: [$old[$key][] | select($after[.tag] != null and . != $after[.tag]) | .tag],
        remove: [$old[$key][] | select($after[.tag] == null) | .tag]
      };
    { inbounds: delta("inbounds"), outbounds: delta("outbounds"), rulesChanged: ($old.routing != $new.routing) }
  ' "$old" "$XRAY_CONFIG" >"$plan" || return 1

  if jq -e '.outbounds.replace | length > 0' "$plan" >/dev/null; then
    jq '{outbounds: [.outbounds.replace[] | {tag: .}]}' "$plan" >"$plan.remove" &&
      xray_config_api rmo "$plan.remove" >/dev/null || return 1
  fi
  if jq -e '.outbounds.add | length > 0' "$plan" >/dev/null; then
    jq '{outbounds: .outbounds.add}' "$plan" >"$plan.outbounds" &&
      xray_config_api ado "$plan.outbounds" >/dev/null || return 1
  fi

  if jq -e '.inbounds | (.remove + .replace) | length > 0' "$plan" >/dev/null; then
    jq '{inbounds: [(.inbounds.remove + .inbounds.replace)[] | {tag: .}]}' "$plan" >"$plan.remove" &&
      xray_config_api rmi "$plan.remove" >/dev/null || return 1
  fi
  if jq -e '.inbounds.add | length > 0' "$plan" >/dev/null; then
    jq '{inbounds: .inbounds.add}' "$plan" >"$plan.inbounds" &&
      xray_config_api adi "$plan.inbounds" >/dev/null || return 1
  fi

  if jq -e '.rulesChanged' "$plan" >/dev/null; then
    jq '{routing}' "$XRAY_CONFIG" >"$plan.routing" &&
      (export XRAY_LOCATION_ASSET="$BIN_DIR"; xray_config_api adrules "$plan.routing") >/dev/null || return 1
  fi
  if jq -e '.outbounds.remove | length > 0' "$plan" >/dev/null; then
    jq '{outbounds: [.outbounds.remove[] | {tag: .}]}' "$plan" >"$plan.remove" &&
      xray_config_api rmo "$plan.remove" >/dev/null || return 1
  fi

  service_ready "$CORE_SERVICE"
}

save_last_good() {
  local tmp
  tmp="$(mktemp "$DATA_DIR/.last-good.XXXXXX")" || return 1
  if tar -C "$CONFIG_DIR" -cf "$tmp" "${ENV_FILE##*/}" nodes.conf &&
    mv -fT "$tmp" "$DATA_DIR/last-good.tar"; then
    return 0
  fi
  rm -f -- "$tmp"
  return 1
}

apply_runtime_config() {
  local snapshot="${CONFIG_SNAPSHOT:-}" success="${1:-配置已生效}" warp_mode="${2:-}"
  local release_origin_port="${3:-}"
  local file previous restore_failed=0 applied=0 units_changed=0 core_unit_changed=0
  local core_touched=0 nginx_touched=0 argo_touched=0 warp_touched=0 old_warp_port=""
  local timer_touched=0
  local core_unit="/etc/systemd/system/${CORE_SERVICE}.service"
  local argo_unit="/etc/systemd/system/${ARGO_SERVICE}.service"
  local timer_unit="/etc/systemd/system/${TRAFFIC_TIMER}.timer"
  [[ -n "$snapshot" && -d "$snapshot" ]] || die "缺少配置事务快照."
  [[ "${UI_AFTER_INPUT:-0}" != 1 ]] || after_menu_selection
  info "应用配置"
  if [[ "${manual_apply:-0}" == 1 ]]; then
    old_warp_port="$old_proxy"
  elif [[ -n "$warp_mode" ]]; then
    old_warp_port="$(
      ENV_FILE="$snapshot/${ENV_FILE##*/}"
      load_env
      if [[ "$WARP_ENABLED" == 1 ]] && warp_proxy_listening; then printf '%s' "$WARP_PROXY_PORT"; fi
    )"
  fi
  if (write_xray_config && check_changed_listeners "$snapshot" &&
    save_env && write_nginx_config && write_services && generate_nodes); then
    applied=1
    if [[ -n "$warp_mode" && "$WARP_ENABLED" == 1 ]] && ! warp_proxy_listening; then
      warp_touched=1
      (configure_warp_proxy "$warp_mode") &&
        warp_proxy_listening || applied=0
    fi
    for file in "$core_unit" "$argo_unit" "/etc/systemd/system/${TRAFFIC_SERVICE}.service" "$timer_unit"; do
      if ! cmp -s -- "$file" "$snapshot/${file##*/}"; then units_changed=1; fi
    done
    if ((applied && units_changed)); then systemctl daemon-reload || applied=0; fi
    if ((applied)) && ! cmp -s -- "$timer_unit" "$snapshot/${timer_unit##*/}"; then
      timer_touched=1
      systemctl try-restart "${TRAFFIC_TIMER}.timer" || applied=0
    fi
    if ! cmp -s -- "$core_unit" "$snapshot/${core_unit##*/}"; then core_unit_changed=1; fi
    if ((applied)) && [[ -n "$release_origin_port" ]]; then
      nginx_touched=1
      reload_origin && wait_for_origin_port_release "$release_origin_port" || applied=0
    fi
    if ((applied)) && { ((core_unit_changed)) || ! cmp -s -- "$XRAY_CONFIG" "$snapshot/${XRAY_CONFIG##*/}"; }; then
      core_touched=1
      (traffic_collect) >/dev/null 2>&1 || true
      if ((!core_unit_changed)) && hot_reload_xray "$snapshot/${XRAY_CONFIG##*/}" "$snapshot/hot-reload.json"; then
        info "Xray 已热更新."
      else
        yellow "配置需要重启 Xray 核心."
        systemctl restart "$CORE_SERVICE" && wait_for_services "$CORE_SERVICE" || applied=0
      fi
    fi
    if ((applied && !nginx_touched)) && ! cmp -s -- "$NGINX_CONFIG" "$snapshot/${NGINX_CONFIG##*/}"; then
      nginx_touched=1
      reload_origin || applied=0
    fi
    if ((applied)) && ! cmp -s -- "$argo_unit" "$snapshot/${argo_unit##*/}"; then
      argo_touched=1
      systemctl restart "$ARGO_SERVICE" && wait_for_services "$ARGO_SERVICE" || applied=0
    fi
  fi
  if ((applied)); then
    rm -rf -- "$snapshot"
    unset CONFIG_SNAPSHOT CONFIG_SNAPSHOT_FILES
    save_last_good || yellow "未能保存上次有效配置"
    release_config_lock
    green "$success"
    return 0
  fi

  if [[ "${manual_apply:-0}" == 1 ]]; then
    red "配置验证失败 · 正在恢复运行文件"
  else
    red "配置验证失败 · 正在恢复修改前配置"
  fi
  if ((core_touched)); then report_runtime_config_failure "$CORE_SERVICE"; fi
  if ((argo_touched)); then report_runtime_config_failure "$ARGO_SERVICE"; fi
  for file in "${CONFIG_SNAPSHOT_FILES[@]}"; do
    previous="$snapshot/${file##*/}"
    if [[ -e "$previous" || -L "$previous" ]]; then
      if [[ "$file" == "$SUBSCRIPTION_DIR/"* ]]; then
        restore_subscription_file "$previous" "$file" || restore_failed=1
      else
        cp -a --remove-destination -- "$previous" "$file" || restore_failed=1
      fi
    else
      rm -f -- "$file" || restore_failed=1
    fi
  done
  unset CONFIG_SNAPSHOT CONFIG_SNAPSHOT_FILES
  if ((restore_failed)); then
    die "配置恢复失败, 快照位于 ${snapshot}."
  fi
  rm -rf -- "$snapshot"
  if [[ "${manual_apply:-0}" == 1 ]]; then
    local rollback_ports="$previous_core_ports"
  else
    load_env
  fi
  if ((warp_touched)) && [[ -n "$old_warp_port" ]]; then
    (
      WARP_ENABLED=1 WARP_PROXY_PORT="$old_warp_port"
      configure_warp_proxy auto && warp_proxy_listening
    ) || restore_failed=1
  fi
  if ((units_changed)); then systemctl daemon-reload || restore_failed=1; fi
  if ((timer_touched)); then systemctl try-restart "${TRAFFIC_TIMER}.timer" || restore_failed=1; fi
  if ((core_touched)); then
    systemctl restart "$CORE_SERVICE" && wait_for_services "$CORE_SERVICE" || restore_failed=1
  fi
  if ((nginx_touched)); then reload_origin || restore_failed=1; fi
  if ((argo_touched)); then
    systemctl restart "$ARGO_SERVICE" && wait_for_services "$ARGO_SERVICE" || restore_failed=1
  fi
  release_config_lock
  if ((restore_failed)); then
    red "已恢复原配置, 服务未能恢复运行."
  elif [[ "${manual_apply:-0}" == 1 ]]; then
    red "配置未生效 · 已恢复运行文件, 请检查手动修改."
  else
    red "配置未生效 · 已恢复修改前配置"
  fi
  return 1
}

list_node_profiles() {
  local tag protocol path port socks outbound mode
  local tag_width=13 protocol_width=8 path_width=14 width tag_rule path_rule outbound_width=18 outbound_rule index=0
  local -a outbounds=()
  detect_public_ips
  while read_node tag protocol path port socks; do
    width="$(display_width "$tag")"; ((width <= tag_width)) || tag_width="$width"
    width="$(display_width "$path")"; ((width <= path_width)) || path_width="$width"
    outbound="$(node_outbound_value "$socks")"
    printf -v outbound '%-6s · %s' "${outbound%% · *}" "${outbound#* · }"
    outbounds+=("$outbound")
    width="$(display_width "$outbound")"; ((width <= outbound_width)) || outbound_width="$width"
  done <"$NODES_CONFIG"
  UI_TIGHT_SECTION=1
  subsection "节点列表"
  printf '%s%s' "$C_BOLD" "$C_BRIGHT_CYAN"
  pad_right "$(ui_text '标签')" "$tag_width"; printf '  '; pad_right "$(ui_text '协议')" "$protocol_width"; printf '  '; pad_right "$(ui_text '传输路径')" "$path_width"
  printf '  '; pad_right "$(ui_text '端口')" 5; printf '  '; pad_right "$(ui_text 出站)" "$outbound_width"; printf '  WARP%s\n' "$C_RESET"
  printf -v tag_rule '%*s' "$tag_width" ''
  printf -v path_rule '%*s' "$path_width" ''
  printf -v outbound_rule '%*s' "$outbound_width" ''
  printf '%s%s  --------  %s  -----  %s  ------%s\n' "$C_DIM" "${tag_rule// /-}" "${path_rule// /-}" "${outbound_rule// /-}" "$C_RESET"
  while read_node tag protocol path port socks mode; do
    printf '%s' "$C_BRIGHT_WHITE"; pad_right "$tag" "$tag_width"; printf '%s  %s' "$C_RESET" "$C_BRIGHT_BLUE"
    pad_right "$(protocol_label "$protocol")" "$protocol_width"; printf '%s  %s' "$C_RESET" "$C_BRIGHT_WHITE"; pad_right "$path" "$path_width"
    printf '%s  %s' "$C_RESET" "$C_BRIGHT_MAGENTA"; pad_right "$port" 5; printf '%s  %s' "$C_RESET" "$C_BRIGHT_MAGENTA"
    pad_right "${outbounds[index]}" "$outbound_width"
    index=$((index + 1))
    printf '%s  %s\n' "$C_RESET" "${mode^}"
  done <"$NODES_CONFIG"
}

# An empty old tag appends a row. An empty replacement removes it.
write_node_change() {
  local wanted="$1" replacement="$2" candidate
  candidate="$(mktemp "${NODES_CONFIG}.XXXXXX")" || return 1
  if ! NODE_WANTED="$wanted" NODE_ROW="$replacement" awk -F'|' '
    BEGIN { wanted=ENVIRON["NODE_WANTED"]; row=ENVIRON["NODE_ROW"] }
    ("x" $1) == ("x" wanted) { found=1; if (length(row)) print row; next }
    { print }
    END { if (!length(wanted)) print row; else if (!found) exit 1 }
  ' "$NODES_CONFIG" >"$candidate" || ! (NODES_CONFIG="$candidate"; validate_nodes_config); then
    rm -f -- "$candidate"
    return 1
  fi
  begin_config_change
  if ! mv -f -- "$candidate" "$NODES_CONFIG"; then
    rm -f -- "$candidate"
    die "无法写入节点配置."
  fi
}

add_node_profile() {
  local tag protocol path port socks default_port
  brand "${PROJECT_NAME} · 添加节点" default
  validate_environment
  validate_nodes_config
  list_node_profiles
  default_port="$(next_node_port)"
  section "节点参数"
  read_input "节点标签: " tag
  [[ "$tag" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]] || die "节点标签无效 · 仅支持字母, 数字, 下划线和连字符"
  ! awk -F'|' -v tag="$tag" '$1 == tag {found=1} END {exit !found}' "$NODES_CONFIG" ||
    die "节点标签已存在: ${tag}"
  read_input "节点协议 [VLESS/VMess/Trojan/VLESS XHTTP/Shadowsocks]: " protocol
  protocol="${protocol,,}"
  [[ "$protocol" != "vless xhttp" ]] || protocol=vless-xhttp
  [[ "$protocol" =~ ^(vless|vmess|trojan|vless-xhttp|shadowsocks)$ ]] || die "节点协议无效 · 仅支持 VLESS / VMess / Trojan / VLESS XHTTP / Shadowsocks"
  read_input "传输路径 [/path]: " path
  valid_path "$path" || die "传输路径无效 · 必须以 / 开头, 且使用有效路径字符"
  ! awk -F'|' -v path="$path" '$3 == path {found=1} END {exit !found}' "$NODES_CONFIG" ||
    die "传输路径冲突 · ${path} 已被其他节点使用"
  read_input "监听端口 [${default_port}]: " port
  port="${port:-$default_port}"
  valid_port "$port" || die "本地端口无效 · 端口范围必须为 1-65535"
  port=$((10#$port))
  ((port != 10#$ORIGIN_PORT)) || die "本地端口冲突 · ${port} 被 Argo 回源占用"
  ((port != XRAY_STATS_PORT)) || die "本地端口冲突 · ${port} 被 Xray Stats API 占用"
  { [[ "$WARP_ENABLED" != 1 ]] || ((port != 10#$WARP_PROXY_PORT)); } ||
    die "本地端口冲突 · ${port} 被 WARP SOCKS5 占用"
  ! awk -F'|' -v port="$port" '$4+0 == port {found=1} END {exit !found}' "$NODES_CONFIG" ||
    die "本地端口冲突 · ${port} 已被占用"
  node_outbound_hints
  read_input "节点代理 [默认直连]: " socks
  [[ "${socks,,}" != direct ]] || socks=""
  valid_node_outbound "$socks" || die "节点代理无效 · 使用 http://user:pass@host:port 或 socks5://user:pass@host:port, 或留空使用 direct"
  case "$socks" in
    ""|direct|direct:ipv4|direct:ipv6)
      select_node_egress "$socks"
      socks="$NODE_EGRESS"
      ;;
  esac
  write_node_change "" "$tag|$protocol|$path|$port|$socks|global|||" || return 1
  apply_runtime_config "节点已添加: ${tag}"
}

change_origin_port() {
  local value first_port last_port node_count candidate
  local previous_origin=$((10#$ORIGIN_PORT)) release_origin_port=""
  brand "${PROJECT_NAME} · Argo 回源" default
  subsection "当前配置"
  key_value "回源地址" "127.0.0.1:${ORIGIN_PORT}"
  section "修改配置"
  menu_hint "节点监听端口将从新回源端口之后依次分配."
  read_input "Argo Tunnel 回源端口 [${ORIGIN_PORT}]: " value
  value="${value:-$ORIGIN_PORT}"
  valid_port "$value" || die "Argo 回源端口无效 · 端口范围必须为 1-65535"
  value=$((10#$value))
  ((value != previous_origin)) || return 0
  validate_nodes_config
  node_count="$(awk 'END {print NR}' "$NODES_CONFIG")"
  first_port=$((value + 1))
  last_port=$((value + node_count))
  ((last_port <= 65535)) || die "端口过大, 无法为全部节点顺延监听端口."
  ((XRAY_STATS_PORT < value || XRAY_STATS_PORT > last_port)) ||
    die "回源或顺延后的节点端口会占用流量统计 API 端口 ${XRAY_STATS_PORT}."
  if [[ "$WARP_ENABLED" == 1 ]]; then
    ((10#$WARP_PROXY_PORT < value || 10#$WARP_PROXY_PORT > last_port)) ||
      die "回源或顺延后的节点端口会占用 WARP SOCKS5 端口 ${WARP_PROXY_PORT}."
  fi
  if ((previous_origin >= first_port && previous_origin <= last_port)); then
    if awk -F'|' -v port="$value" '$4+0 == port {found=1} END {exit !found}' "$NODES_CONFIG"; then
      die "新旧监听端口互相占用, 请先切换到不重叠的回源端口."
    fi
    release_origin_port="$previous_origin"
  fi
  begin_config_change
  if ! candidate="$(mktemp "${NODES_CONFIG}.XXXXXX")" ||
    ! awk -F'|' -v OFS='|' -v port="$first_port" '{$4=port++; print}' "$NODES_CONFIG" >"$candidate" ||
    ! chmod 600 "$candidate" || ! mv -f -- "$candidate" "$NODES_CONFIG"; then
    [[ -z "$candidate" ]] || rm -f -- "$candidate"
    rm -rf -- "$CONFIG_SNAPSHOT"
    unset CONFIG_SNAPSHOT CONFIG_SNAPSHOT_FILES
    die "无法更新节点监听端口."
  fi
  ORIGIN_PORT="$value"
  apply_runtime_config "" "" "$release_origin_port" || return 1
  green "Argo 回源已更新: 127.0.0.1:${ORIGIN_PORT}"
  yellow "请同步确认 Cloudflare Public Hostname Service 为 http://127.0.0.1:${ORIGIN_PORT}"
}

delete_node_profile() {
  local tag answer
  brand "${PROJECT_NAME} · 删除节点" default
  validate_environment
  validate_nodes_config
  list_node_profiles
  section "删除操作"
  [[ "$(awk 'END {print NR}' "$NODES_CONFIG")" -gt 1 ]] || die "至少必须保留一个节点."
  read_input "节点标签: " tag
  awk -F'|' -v wanted="$tag" '$1 == wanted {found=1} END {exit !found}' "$NODES_CONFIG" || die "未找到节点: ${tag}"
  read_input "确认删除节点 ${tag}? [y/N]: " answer
  is_confirmed "$answer" || { yellow "已取消删除 · 配置未变更"; return 0; }
  write_node_change "$tag" "" || return 1
  apply_runtime_config "节点已删除: ${tag}"
}

edit_node_profile() {
  local mode domains sites family
  local wanted tag protocol path port socks new_tag new_protocol new_path new_port new_socks
  brand "${PROJECT_NAME} · 修改节点" default
  validate_environment
  validate_nodes_config
  list_node_profiles
  section "选择节点"
  tag=""
  read_input "节点标签: " wanted
  [[ -n "$wanted" ]] || die "节点标签不能为空."
  while read_node tag protocol path port socks mode domains sites family; do
    [[ "$tag" == "$wanted" ]] && break
  done <"$NODES_CONFIG"
  [[ "${tag:-}" == "$wanted" ]] || die "未找到节点: ${wanted}"
  section "新的节点参数"
  read_input "节点标签 [${tag}]: " new_tag
  new_tag="${new_tag:-$tag}"
  [[ "$new_tag" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]] || die "节点标签无效 · 仅支持字母, 数字, 下划线和连字符"
  ! awk -F'|' -v wanted="$wanted" -v value="$new_tag" '$1 != wanted && $1 == value {found=1} END {exit !found}' "$NODES_CONFIG" ||
    die "节点标签已存在: ${new_tag}"
  tag="$new_tag"
  read_input "节点协议 [$(protocol_label "$protocol")]: " new_protocol
  new_protocol="${new_protocol:-$protocol}"; new_protocol="${new_protocol,,}"
  case "$new_protocol" in xhttp|"vless xhttp") new_protocol=vless-xhttp ;; ss) new_protocol=shadowsocks ;; esac
  [[ "$new_protocol" =~ ^(vless|vmess|trojan|vless-xhttp|shadowsocks)$ ]] || die "节点协议无效 · 仅支持 VLESS / VMess / Trojan / VLESS XHTTP / Shadowsocks"
  protocol="$new_protocol"
  read_input "传输路径 [${path}]: " new_path
  new_path="${new_path:-$path}"
  valid_path "$new_path" || die "传输路径无效 · 必须以 / 开头, 且使用有效路径字符"
  ! awk -F'|' -v wanted="$wanted" -v value="$new_path" '$1 != wanted && $3 == value {found=1} END {exit !found}' "$NODES_CONFIG" ||
    die "传输路径冲突 · ${new_path} 已被其他节点使用"
  path="$new_path"
  read_input "监听端口 [${port}]: " new_port
  new_port="${new_port:-$port}"
  valid_port "$new_port" || die "本地端口无效 · 端口范围必须为 1-65535"
  new_port=$((10#$new_port))
  ((new_port != 10#$ORIGIN_PORT)) || die "本地端口冲突 · ${new_port} 被 Argo 回源占用"
  ((new_port != XRAY_STATS_PORT)) || die "本地端口冲突 · ${new_port} 被 Xray Stats API 占用"
  { [[ "$WARP_ENABLED" != 1 ]] || ((new_port != 10#$WARP_PROXY_PORT)); } ||
    die "本地端口冲突 · ${new_port} 被 WARP SOCKS5 占用"
  ! awk -F'|' -v wanted="$wanted" -v value="$new_port" '$1 != wanted && $4+0 == value {found=1} END {exit !found}' "$NODES_CONFIG" ||
    die "本地端口冲突 · ${new_port} 已被占用"
  port="$new_port"
  node_outbound_hints edit
  local proxy_type=Direct
  case "$socks" in
    http://*) proxy_type=HTTP ;;
    socks5://*) proxy_type=SOCKS5 ;;
  esac
  read_input "节点代理 [已配置 $proxy_type]: " new_socks
  [[ "${new_socks,,}" == direct ]] && new_socks="" || new_socks="${new_socks:-$socks}"
  valid_node_outbound "$new_socks" || die "节点代理无效 · 使用 http://user:pass@host:port 或 socks5://user:pass@host:port, 或输入 Direct"
  case "$new_socks" in
    ""|direct|direct:ipv4|direct:ipv6)
      select_node_egress "$new_socks"
      new_socks="$NODE_EGRESS"
      ;;
  esac
  socks="$new_socks"
  write_node_change "$wanted" "$tag|$protocol|$path|$port|$socks|$mode|$domains|$sites|$family" || return 1
  apply_runtime_config "节点已修改: ${tag}" || return 1
  traffic_rename_tag "$wanted" "$tag" || yellow "节点已修改, 但旧标签的历史统计未能迁移."
}


is_warp_keyword() {
  [[ "${1,,}" =~ ^[[:space:]]*$2[[:space:]]*$ ]]
}

edit_warp_rules() {
  local name title label add_prompt delete_prompt normalizer missing empty input normalized current result rule
  local -a rules
  case "$1" in
    domains)
      title="WARP 域名"; name="域名规则"; label="域名"
      add_prompt="新增域名 [逗号分隔]: "; delete_prompt="要删除的域名: "
      normalizer=normalize_warp_domains
      missing="当前没有 WARP 域名."; empty="新增域名不能为空."
      ;;
    geosites)
      title="WARP geosite"; name="geosite 规则"; label="分类"
      add_prompt="新增分类 [逗号分隔: google,openai]: "; delete_prompt="要删除的分类: "
      normalizer=normalize_warp_geosites
      missing="当前没有 geosite 分类."; empty="geosite 分类不能为空."
      ;;
  esac
  [[ "$WARP_ENABLED" == 1 ]] || die "请先启用 WARP 分流."
  local -n configured="$2"
  current="$("$normalizer" "$configured")" || return 1
  brand "${PROJECT_NAME} · $title" default
  subsection "当前规则"
  key_value "$name" "${current:-无}"
  section "规则操作"
  menu_item 1 "添加${label}"
  menu_item 2 "删除${label}"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "
  case "$REPLY" in
    1)
      if [[ "$1" == geosites ]]; then
        menu_hint_link "geosite url" "https://xtls.github.io/en/tools/geofileviewer.html"
      fi
      read_input "$add_prompt" input || return 1
      normalized="$("$normalizer" "$input")" || return 1
      [[ -n "$normalized" ]] || die "$empty"
      result="$("$normalizer" "${current},${normalized}")" || return 1
      ;;
    2)
      [[ -n "$current" ]] || die "$missing"
      read_input "$delete_prompt" input || return 1
      normalized="$("$normalizer" "$input")" || return 1
      [[ -n "$normalized" ]] || die "${label}不能为空."
      [[ "$normalized" != *,* ]] || die "每次只能删除一个${label}."
      [[ ",$current," == *",$normalized,"* ]] || die "未找到${label}: ${normalized}"
      result=""
      IFS=',' read -ra rules <<<"$current"
      for rule in "${rules[@]}"; do
        [[ "$rule" == "$normalized" ]] || result+="${result:+,}${rule}"
      done
      ;;
    0) exit 0 ;;
    *) die "无效选项: ${REPLY:-空}(请输入 0, 1 或 2)" ;;
  esac
  configured="$result"
}

configure_warp_rules() {
  local -n global_rules="$2"
  local edited_rules="$global_rules"
  edit_warp_rules "$1" edited_rules || return 1
  [[ "$edited_rules" != "$global_rules" ]] || return 0
  begin_config_change
  global_rules="$edited_rules"
  apply_runtime_config
}

ensure_warp_geosite_data() (
  local staging version temporary="" categories
  [[ "$WARP_ENABLED" == 1 && ! -s "$BIN_DIR/geosite.dat" ]] || return 0
  categories="$(warp_geosite_categories)" || return 1
  [[ -n "$categories" ]] || return 0
  version="$(local_xray_version)" || return 1
  [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "无法确认本地 Xray 版本, 请先更新组件."
  detect_arch
  staging="$(mktemp -d)" || return 1
  trap 'rm -rf -- "$staging"; [[ -z "$temporary" ]] || rm -f -- "$temporary"' EXIT
  stage_xray "$version" "$staging/xray" || return 1
  temporary="$(mktemp "$BIN_DIR/.geosite.XXXXXX")" || return 1
  install -m 644 "$staging/xray.geosite" "$temporary" &&
    mv -f -- "$temporary" "$BIN_DIR/geosite.dat"
)

# Read the sibling's generated WARP fields without evaluating shell code.
peer_warp_port() {
  local key value enabled=0 port=""
  [[ -r "$PEER_ENV_FILE" ]] || return 0
  while IFS='=' read -r key value; do
    case "$key" in
      WARP_ENABLED) enabled="${value//[\'\"]/}" ;;
      WARP_PROXY_PORT) port="${value//[\'\"]/}" ;;
    esac
  done <"$PEER_ENV_FILE"
  if [[ "$enabled" == 1 ]] && valid_port "$port"; then
    printf '%s\n' "$((10#$port))"
  fi
}

validate_shared_warp_port() {
  local peer_port
  [[ "$WARP_ENABLED" == 1 ]] || return 0
  peer_port="$(peer_warp_port)" || return 1
  if [[ -n "$peer_port" && "$((10#$WARP_PROXY_PORT))" != "$peer_port" ]]; then
    die "另一项目正在使用 WARP SOCKS5 端口 ${peer_port}. 请使用该共享端口."
  fi
}

check_warp_proxy_port() {
  local port="$((10#$WARP_PROXY_PORT))" mode="${1:-available}" listeners warp_pid
  if ! listeners="$(ss -lntpH "sport = :${port}" 2>/dev/null)"; then
    [[ "$mode" == ready ]] || red "无法检查监听端口 ${port}."
    return 1
  fi
  if [[ -z "$listeners" ]]; then
    [[ "$mode" == available ]]
    return
  fi
  warp_pid="$(systemctl show warp-svc -p MainPID --value 2>/dev/null || true)"
  if [[ "$warp_pid" =~ ^[1-9][0-9]*$ ]] && awk -v pid="pid=${warp_pid}," -v endpoint="127.0.0.1:$port" -v mode="$mode" '
    {
      if ($4 == endpoint) loopback = 1
      if (!gsub(pid, "") || /pid=[0-9]+,/) foreign = 1
    }
    END {exit (foreign || (mode == "ready" && !loopback))}
  ' <<<"$listeners"; then
    return 0
  fi
  [[ "$mode" == ready ]] || red "配置所需的本地端口已被占用: ${port}"
  return 1
}

warp_proxy_listening() {
  systemctl is-active --quiet warp-svc 2>/dev/null && check_warp_proxy_port ready
}

configure_warp_proxy() {
  local mode="${1:-prompt}" attempt
  [[ "$WARP_ENABLED" == 1 ]] || return 0
  validate_shared_warp_port || return 1
  warp_proxy_listening && return 0
  check_warp_proxy_port || return 1
  install_cloudflare_warp "$mode"
  systemctl enable --now warp-svc >/dev/null 2>&1 || die "无法启动 warp-svc."
  for attempt in {1..20}; do
    warp-cli --accept-tos status >/dev/null 2>&1 && break
    ((attempt < 20)) || die "warp-svc 尚未就绪, 无法连接 WARP 本地控制接口."
    sleep 0.5
  done
  ensure_warp_registration
  warp-cli --accept-tos mode proxy >/dev/null &&
    warp-cli --accept-tos proxy port "$WARP_PROXY_PORT" >/dev/null &&
    warp-cli --accept-tos connect >/dev/null ||
    die "无法把 WARP 客户端切换到本地代理模式."
  for attempt in {1..20}; do
    warp_proxy_listening && return 0
    sleep 0.5
  done
  die "WARP SOCKS5 未就绪."
}

select_warp_egress() {
  local -n selected_family="$1"
  if [[ -n "${2:-}" ]]; then
    after_menu_selection
    brand "WARP 出口" default "$2"
  else
    brand "${PROJECT_NAME} · WARP 出口" default
  fi
  key_value "当前出口" "warp-${selected_family/ipv/IPv}"
  section "出口选择"
  menu_item 1 "warp-IPv4"
  menu_item 2 "warp-IPv6"
  menu_item 0 "退出脚本"
  ui_line
  read_input "请选择 [默认]: " REPLY || exit 0
  if [[ "$REPLY" =~ ^[0-9]+$ ]]; then after_menu_selection; fi
  case "$REPLY" in
    "") ;;
    1) selected_family=ipv4 ;;
    2) selected_family=ipv6 ;;
    *) die "WARP 出口选项无效." ;;
  esac
}

configure_warp_egress() {
  local family="$WARP_IP_FAMILY"
  [[ "$WARP_ENABLED" == 1 ]] || die "请先启用 WARP 分流."
  select_warp_egress family || return 1
  [[ -n "$REPLY" ]] || return 0
  begin_config_change
  WARP_IP_FAMILY="$family"
  apply_runtime_config "WARP 出口已更新"
}

read_warp_egress() {
  local -n configured_family="$1"
  local input
  read_input "WARP 出口 [warp-IPv4 / warp-IPv6; 默认 warp-${WARP_IP_FAMILY/ipv/IPv}]: " input || return 1
  case "${input,,}" in
    "") configured_family="$WARP_IP_FAMILY" ;;
    warp-ipv4) configured_family=ipv4 ;;
    warp-ipv6) configured_family=ipv6 ;;
    *) die "WARP 出口选项无效." ;;
  esac
}

edit_node_rules() {
  local normalize="$1" current="$2" input="$3" item rule
  local -a edits
  IFS=',' read -ra edits <<<"$input"
  for item in "${edits[@]}"; do
    item="${item//[[:space:]]/}"
    [[ -n "$item" ]] || continue
    rule="$("$normalize" "${item#[+-]}")" || return 1
    [[ -n "$rule" ]] || return 1
    if [[ "$item" == -* ]]; then
      current=",$current,"
      current="${current/,$rule,/,}"
      current="${current#,}"
      current="${current%,}"
    elif [[ ",$current," != *",$rule,"* ]]; then
      current+="${current:+,}$rule"
    fi
  done
  printf '%s\n' "$current"
}

edit_node_warp() {
  local wanted tag protocol path port socks mode domains sites family node_policy
  [[ "$WARP_ENABLED" == 1 ]] || die "请先启用 WARP 分流."
  brand "${PROJECT_NAME} · 节点 WARP" default
  validate_environment
  validate_nodes_config
  list_node_profiles
  section "选择节点"
  read_input "节点标签: " wanted
  [[ -n "$wanted" ]] || die "节点标签不能为空."
  while read_node tag protocol path port socks mode domains sites family <&3; do
    [[ "$tag" == "$wanted" ]] || continue
    subsection "当前配置"
    key_value "WARP 分流" "${mode^}"
    if [[ "$mode" == custom ]]; then
      key_value "域名规则" "${domains:-无}"
      key_value "geosite 规则" "${sites:-无}"
      key_value "WARP 出口" "${family/warp:ipv/warp-IPv}"
    fi
    select_node_warp "$family" "$domains" "$sites" "$mode" || return 0
    [[ "$node_policy" != "$mode|$domains|$sites|$family" ]] || return 0
    write_node_change "$wanted" "$tag|$protocol|$path|$port|$socks|$node_policy" || return 1
    apply_runtime_config "节点已修改: ${tag}"
    return
  done 3<"$NODES_CONFIG"
  die "未找到节点: ${wanted}"
}

select_node_warp() {
  local family="${1:-}" domains="${2:-}" sites="${3:-}" mode="${4:-global}" choice input
  section "WARP 分流"
  menu_hint "Global · 跟随全局"
  menu_hint "Custom · 独立设置"
  menu_hint "Off    · 跳过 WARP"
  read_input "分流模式 [${mode^}]: " choice || return 1
  choice="${choice:-$mode}"
  case "${choice,,}" in
    global) node_policy="global|||" ;;
    custom)
      family="${family#warp:}"
      family="${family:-ipv4}"
      menu_hint "逗号分隔, + 添加, - 删除, 省略符号则添加."
      menu_hint "All 匹配全部目标, None 清空当前项."
      read_input "域名规则 [${domains:-无}]: " input || return 1
      if is_warp_keyword "$input" all; then domains=all; sites=""
      elif is_warp_keyword "$input" none; then domains=""
      else domains="$(edit_node_rules normalize_warp_domains "$domains" "$input")" || die "节点 WARP 配置无效."; fi
      if [[ "$domains" != all ]]; then
        menu_hint "geosite · https://xtls.github.io/en/tools/geofileviewer.html"
        read_input "geosite 规则 [${sites:-无}]: " input || return 1
        if is_warp_keyword "$input" none; then sites=""
        else sites="$(edit_node_rules normalize_warp_geosites "$sites" "$input")" || die "节点 WARP 配置无效."; fi
      fi
      read_input "WARP 出口 [warp-IPv4 / warp-IPv6; 默认 warp-IP${family#ip}]: " input || return 1
      case "${input,,}" in
        "") ;;
        warp-ipv4|warp-ipv6) family="${input,,}"; family="${family#warp-}" ;;
        *) die "WARP 出口选项无效." ;;
      esac
      node_policy="$(normalize_node_warp_rule "$family" "$domains" "$sites")" || die "节点 WARP 配置无效."
      ;;
    off) node_policy="off|||" ;;
    *) die "分流模式无效." ;;
  esac
}

configure_warp() {
  local default_port port targets categories answer family
  brand "${PROJECT_NAME} · WARP 分流" default
  subsection "当前状态"
  state_value "WARP" "$(warp_status)"
  key_value "SOCKS5" "127.0.0.1:${WARP_PROXY_PORT}"
  key_value "域名规则" "${WARP_DOMAINS:-无}"
  key_value "geosite 规则" "${WARP_GEOSITES:-无}"
  key_value "WARP 出口" "warp-${WARP_IP_FAMILY/ipv/IPv}"
  section "WARP 开关"
  menu_item 1 "启用 WARP"
  menu_item 2 "停用 WARP"
  section "分流规则"
  menu_item 3 "域名规则"
  menu_item 4 "geosite 规则"
  section "出口选择"
  menu_item 5 "WARP 出口"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "
  case "$REPLY" in
    1)
      brand "${PROJECT_NAME} · WARP 配置" default
      subsection "当前配置"
      state_value "WARP" "$(warp_status)"
      key_value "SOCKS5 端口" "$WARP_PROXY_PORT"
      key_value "域名规则" "${WARP_DOMAINS:-无}"
      key_value "geosite 规则" "${WARP_GEOSITES:-无}"
      key_value "WARP 出口" "warp-${WARP_IP_FAMILY/ipv/IPv}"
      section "修改配置"
      default_port="$(peer_warp_port)" || return 1
      default_port="${default_port:-$WARP_PROXY_PORT}"
      read_input "WARP 本地 SOCKS5 端口 [${default_port}]: " port
      port="${port:-$default_port}"
      valid_port "$port" || die "WARP 代理端口无效."
      port=$((10#$port))
      ((port != 10#$ORIGIN_PORT)) || die "WARP 代理端口不能占用 Argo 回源端口 ${ORIGIN_PORT}."
      ((port != XRAY_STATS_PORT)) || die "WARP 代理端口不能占用流量统计 API 端口 ${XRAY_STATS_PORT}."
      ! awk -F'|' -v port="$port" '$4+0 == port {found=1} END {exit !found}' "$NODES_CONFIG" ||
        die "WARP 代理端口不能占用节点监听端口 ${port}."
      menu_hint "逗号分隔"
      read_input "域名规则 [默认]: " targets
      targets="$(normalize_warp_domains "${targets:-$WARP_DOMAINS}")" || return 1
      menu_hint_link "geosite url" "https://xtls.github.io/en/tools/geofileviewer.html"
      read_input "geosite 规则 [默认]: " categories
      categories="$(normalize_warp_geosites "${categories:-$WARP_GEOSITES}")" || return 1
      if [[ -n "$categories" && ! -s "$BIN_DIR/geosite.dat" ]]; then
        die "缺少 Xray geosite.dat, 请先运行 agx -v 更新组件."
      fi
      read_warp_egress family || return 0
      confirm_warp_install || return 1
      begin_config_change
      WARP_ENABLED=1; WARP_PROXY_PORT="$port"; WARP_DOMAINS="$targets"; WARP_GEOSITES="$categories"
      WARP_IP_FAMILY="$family"
      apply_runtime_config "配置已生效" auto
      ;;
    2)
      [[ "$WARP_ENABLED" == 1 ]] || die "请先启用 WARP 分流."
      read_input "确认停用 WARP 分流? [y/N]: " answer
      is_confirmed "$answer" || { yellow "已取消修改 · 配置未变更"; return 0; }
      begin_config_change
      WARP_ENABLED=0
      apply_runtime_config "WARP 分流已停用"
      ;;
    3) configure_warp_rules domains WARP_DOMAINS ;;
    4) configure_warp_rules geosites WARP_GEOSITES ;;
    5) configure_warp_egress ;;
    *) die "无效选项: ${REPLY:-空}(请输入 0 到 5)" ;;
  esac
}

configure_node_egress() {
  local ipv4_details ipv6_details ipv4_ip ipv6_ip choice selected_family
  local old_family="${OUTBOUND_IP_FAMILY:-auto}"
  detect_public_ips
  ipv4_details="$(public_ipv4_details 2>/dev/null || true)"
  ipv6_details="$(public_ipv6_details 2>/dev/null || true)"
  [[ -n "$ipv4_details" ]] && IFS='|' read -r ipv4_ip _ _ _ <<<"$ipv4_details"
  [[ -n "$ipv6_details" ]] && IFS='|' read -r ipv6_ip _ _ _ <<<"$ipv6_details"

  brand "${PROJECT_NAME} · 节点落地 IP" back
  subsection "公网出口检测"
  ip_value "VPS IPv4" "${ipv4_ip:-$(public_ip_missing 4)}"
  ip_value "VPS IPv6" "${ipv6_ip:-$(public_ip_missing 6)}"
  if [[ -n "$ipv4_details" && -n "$ipv6_details" ]]; then
    section "选择 direct 出站地址族"
    case "$old_family" in
      auto) selected_family="IPv4(默认)" ;;
      ipv4) selected_family="IPv4" ;;
      ipv6) selected_family="IPv6" ;;
    esac
    state_value "当前落地 IP" "$selected_family"
    menu_item 1 "IPv4 直连出站"
    menu_item 2 "IPv6 直连出站"
    menu_item 0 "退出脚本"
    ui_line
    read_choice "请选择节点落地 IP: "; choice="$REPLY"
    case "$choice" in
      1) selected_family=ipv4 ;;
      2) selected_family=ipv6 ;;
      0) exit 0 ;;
      *) die "无效选项(请输入 0, 1 或 2)" ;;
    esac
    if [[ "$old_family" == "$selected_family" ]]; then
      yellow "节点落地 IP 未变更 · 当前为 ${selected_family^^} 直连出站"
      return 0
    fi
  elif [[ -n "$ipv4_details" ]]; then
    selected_family=ipv4
    state_value "可用落地 IP" "仅检测到 IPv4 · 自动使用 IPv4"
    [[ "$old_family" == ipv6 ]] && yellow "IPv6 出口不可用 · 已改用 IPv4 直连"
  elif [[ -n "$ipv6_details" ]]; then
    selected_family=ipv6
    state_value "可用落地 IP" "仅检测到 IPv6 · 自动使用 IPv6"
    [[ "$old_family" == ipv4 ]] && yellow "IPv4 出口不可用 · 已改用 IPv6 直连"
  else
    state_value "公网出口" "公网 IP 查询失败 · 无法确认 IPv4/IPv6"
    menu_hint "探测未成功, 配置未变更."
    return 0
  fi

  [[ "$old_family" == "$selected_family" ]] && return 0
  begin_config_change
  OUTBOUND_IP_FAMILY="$selected_family"
  apply_runtime_config "节点 direct 出站已切换为 ${selected_family^^}"
}

configure_client_fingerprint() {
  local choice fingerprint
  brand "${PROJECT_NAME} · 客户端指纹" default
  key_value "当前指纹" "$CLIENT_FINGERPRINT"
  section "指纹选择"
  menu_item 1 "chrome (默认)"
  menu_item 2 "firefox"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择 [默认]: "; choice="$REPLY"
  [[ -n "$choice" ]] || return 0
  case "$choice" in
    1) fingerprint=chrome ;;
    2) fingerprint=firefox ;;
    *) die "客户端指纹选项无效." ;;
  esac
  begin_config_change
  CLIENT_FINGERPRINT="$fingerprint"
  apply_runtime_config "客户端指纹已更新"
}

load_config_file() {
  local file="$1" line key value line_number=0 seen='|' server_value=""
  local assignment='^[[:blank:]]*([A-Z][A-Z0-9_]*)[[:blank:]]*=[[:blank:]]*(.*)$'
  local bare_value='^[][A-Za-z0-9._~+/:=@,-]*$'
  [[ -f "$file" && ! -L "$file" && -r "$file" ]] || die "配置文件必须是可读的普通文件."
  (( $(wc -c <"$file") <= 65536 )) || die "配置文件超过 64 KiB."
  if IFS= read -r -d '' line <"$file"; then die "配置文件含 NUL 字节."; fi
  while IFS= read -r line || [[ -n "$line" ]]; do
    ((line_number+=1))
    line="${line%$'\r'}"
    ((line_number != 1)) || line="${line#$'\xef\xbb\xbf'}"
    [[ "$line" =~ ^[[:blank:]]*($|#) ]] && continue
    [[ "$line" =~ $assignment ]] || die "第 ${line_number} 行需要 KEY=value 格式."
    key="${BASH_REMATCH[1]}"; value="${BASH_REMATCH[2]}"
    value="${value%"${value##*[![:blank:]]}"}"
    case "$key" in
      UUID|ARGO_DOMAIN|SERVER|SERVER_PORT|ARGO_TOKEN|ORIGIN_PORT|WARP_ENABLED|WARP_PROXY_PORT|WARP_DOMAINS|WARP_GEOSITES|WARP_IP_FAMILY|OUTBOUND_IP_FAMILY|CLIENT_FINGERPRINT) ;;
      *) die "第 ${line_number} 行包含未知配置项: ${key}." ;;
    esac
    [[ "$seen" != *"|${key}|"* ]] || die "第 ${line_number} 行重复定义 ${key}."
    seen+="${key}|"
    if [[ "$value" == \'*\' || "$value" == \"*\" ]]; then
      value="${value:1:${#value}-2}"
    elif [[ "$key" == WARP_DOMAINS || "$key" == WARP_GEOSITES ]]; then
      value="${value//\\,/,}"
    fi
    [[ "$value" =~ $bare_value ]] || die "第 ${line_number} 行的 ${key} 格式无效."
    if [[ "$key" == SERVER ]]; then server_value="$value"
    else printf -v "$key" '%s' "$value"; fi
  done <"$file"
  [[ "$seen" != '|' ]] || die "文件没有可导入的配置项."
  if [[ "$seen" == *'|SERVER|'* ]]; then
    if valid_endpoint_host "$server_value"; then
      SERVER="$server_value"
    elif [[ "$seen" == *'|SERVER_PORT|'* ]]; then
      die "优选入口格式不正确."
    else
      parse_endpoint "$server_value"
    fi
  fi
}

import_configuration() (
  local file="${1:-}" previous_origin answer
  require_root
  if [[ -z "$file" ]]; then
    ui_page "${PROJECT_NAME} · 配置导入" none
    read_input "配置文件绝对路径: " file
    [[ -n "$file" ]] || die "配置文件路径不能为空."
    [[ "$file" == /* ]] || die "配置文件必须使用绝对路径."
  fi
  if [[ ! -f "$ENV_FILE" ]]; then
    install_project local "$file"
    return
  fi
  load_env
  previous_origin="$ORIGIN_PORT"
  load_config_file "$file"
  validate_environment || return 1
  validate_nodes_config
  read_input "应用导入的全局参数? [y/N]: " answer
  is_confirmed "$answer" || return 0
  ensure_warp_geosite_data || return 1
  begin_config_change
  apply_runtime_config "配置导入已完成" auto || return 1
  if ((10#$ORIGIN_PORT != 10#$previous_origin)); then
    info "请在 Cloudflare 将 Public Hostname 的 Service 改为 http://127.0.0.1:${ORIGIN_PORT}."
  fi
)

manage_config() {
  local choice value endpoint token domain
  require_root
  load_env
  [[ -f "$ENV_FILE" ]] || die "${PROJECT_NAME} 尚未安装."
  ensure_nodes_config
  brand "${PROJECT_NAME} · 配置中心" back
  subsection "Argo Tunnel"
  menu_item 1 "Token 与域名"
  menu_item 2 "优选入口"
  menu_item 3 "回源端口"
  menu_item 4 "全局 UUID"
  section "节点管理"
  menu_item 5 "节点列表"
  menu_item 6 "添加节点"
  menu_item 7 "修改节点"
  menu_item 8 "删除节点"
  menu_item 9 "节点 WARP"
  section "路由分流"
  menu_item 10 "WARP 分流"
  section "网络出站"
  menu_item 11 "节点落地 IP"
  menu_item 12 "客户端指纹"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
    1)
      brand "${PROJECT_NAME} · Token / 域名" default
      subsection "当前配置"
      key_value "Argo 域名" "$ARGO_DOMAIN"
      state_value "Token 状态" "$([[ -n "$ARGO_TOKEN" ]] && printf '已配置' || printf '未配置')"
      section "修改配置"
      read_input "Argo Token [$([[ -n "$ARGO_TOKEN" ]] && printf '已配置' || printf '必填')]: " token
      token="${token:-$ARGO_TOKEN}"
      valid_argo_token "$token" || die "Argo Token 无效 · Token 格式检查未通过"
      read_input "Argo 域名 [${ARGO_DOMAIN}]: " domain
      domain="${domain:-$ARGO_DOMAIN}"
      valid_domain "$domain" || die "Argo 域名无效 · 请输入有效域名"
      [[ "$token" != "$ARGO_TOKEN" || "$domain" != "$ARGO_DOMAIN" ]] || return 0
      begin_config_change
      ARGO_TOKEN="$token"; ARGO_DOMAIN="$domain"
      apply_runtime_config
      ;;
    2)
      brand "${PROJECT_NAME} · 优选入口" default
      subsection "当前配置"
      endpoint_value "当前入口" "$SERVER" "$SERVER_PORT"
      section "修改配置"
      local current_endpoint="$SERVER"
      [[ "$current_endpoint" != *:* ]] || current_endpoint="[${current_endpoint}]"
      read_input "优选入口 [${current_endpoint}:${SERVER_PORT}]: " endpoint
      [[ -n "$endpoint" ]] || return 0
      parse_endpoint "$endpoint"
      begin_config_change
      apply_runtime_config
      ;;
    3) change_origin_port ;;
    4)
      brand "${PROJECT_NAME} · 全局 UUID" default
      subsection "当前配置"
      key_value "全局 UUID" "$UUID"
      section "修改配置"
      read_input "全局 UUID [${UUID}]: " value
      value="${value:-$UUID}"
      [[ "$value" != "$UUID" ]] || return 0
      valid_uuid "$value" || die "UUID 无效 · 请输入标准 8-4-4-4-12 UUID"
      begin_config_change
      UUID="$value"
      apply_runtime_config
      ;;
    5) validate_environment && validate_nodes_config && list_node_profiles; return ;;
    6) add_node_profile ;;
    7) edit_node_profile ;;
    8) delete_node_profile ;;
    9) edit_node_warp ;;
    10) configure_warp; return ;;
    11) configure_node_egress; return ;;
    12) configure_client_fingerprint ;;
    *) die "无效选项: ${choice:-空}(请输入 0 到 12)" ;;
  esac
}

backup_project() {
  local output="${1:-}" backup_dir temp_archive stage manifest_dir
  require_root
  [[ -f "$MANAGED_FILE" ]] || die "缺少项目所有权标记, 拒绝备份."
  [[ -f "$NODES_CONFIG" ]] || die "节点配置不存在: ${NODES_CONFIG}"
  brand "${PROJECT_NAME} · 备份节点配置" default
  subsection "备份配置"
  key_value "节点配置" "$NODES_CONFIG"
  key_value "默认目录" "$BACKUP_DIR"
  validate_nodes_config
  if [[ -z "$output" ]]; then
    read_input "备份位置 [dir/.tar.gz | ${BACKUP_DIR}]: " output
    output="${output:-$BACKUP_DIR}"
  fi
  if [[ "$output" != *.tar.gz ]]; then
    backup_dir="${output%/}"
    [[ -n "$backup_dir" ]] || backup_dir="/"
    [[ "$backup_dir" == /* ]] || die "备份文件夹必须使用绝对路径."
    [[ "$backup_dir" != "$WORK_DIR" ]] || die "备份不能直接保存到项目根目录."
    if [[ "$backup_dir" == "$WORK_DIR/"* && "$backup_dir" != "$BACKUP_DIR" ]]; then
      die "项目目录内仅允许使用默认备份目录 ${BACKUP_DIR}."
    fi
    install -d -m 700 "$backup_dir"
    output="${backup_dir}/argo-xray-nodes-backup-$(date +%Y%m%d-%H%M%S).tar.gz"
  fi
  [[ "$output" == /* ]] || die "备份路径必须使用绝对路径."
  [[ "$output" != "$WORK_DIR" ]] || die "备份不能直接保存到项目根目录."
  if [[ "$output" == "$WORK_DIR/"* && "$output" != "$BACKUP_DIR/"* ]]; then
    die "项目目录内仅允许使用默认备份目录 ${BACKUP_DIR}."
  fi
  install -d -m 700 "$(dirname "$output")"
  [[ "$output" == *.tar.gz ]] || die "备份文件必须以 .tar.gz 结尾."
  stage="$(mktemp -d)"
  manifest_dir="${stage}/argo-xray-nodes-backup"
  install -d -m 700 "$manifest_dir"
  install -m 600 "$NODES_CONFIG" "${manifest_dir}/nodes.conf"
  {
    printf 'type=nodes\n'
    printf 'project=%s\n' "$PROJECT_CODE"
    printf 'version=%s\n' "$VERSION"
    printf 'created_at=%s\n' "$(date -Iseconds)"
    printf 'source=%s\n' "$NODES_CONFIG"
  } >"${manifest_dir}/manifest"
  chmod 600 "${manifest_dir}/manifest"
  temp_archive="$(mktemp --suffix=.tar.gz)"
  info "正在创建节点配置备份..."
  if ! tar -C "$stage" -czf "$temp_archive" "argo-xray-nodes-backup"; then
    rm -rf "$stage"
    rm -f "$temp_archive"
    die "备份归档创建失败."
  fi
  rm -rf "$stage"
  mv -f "$temp_archive" "$output"
  chmod 600 "$output"
  printf '\n'
  green "节点配置备份完成: ${output}"
}

validate_backup_archive() {
  local archive="$1" members
  gzip -t "$archive" 2>/dev/null || die "备份归档 gzip 校验失败."
  members="$(tar -tzf "$archive" 2>/dev/null)" || die "无法读取备份归档目录."
  [[ -n "$members" ]] || die "备份归档为空."
  if grep -E '(^|/)\.\.(/|$)|^/' <<<"$members" | grep -q .; then
    die "备份归档包含越界路径, 拒绝恢复."
  fi
  if tar -tvzf "$archive" 2>/dev/null | awk 'substr($1,1,1) !~ /^[-d]$/ {bad=1} END {exit !bad}'; then
    die "备份归档包含符号链接或其他特殊文件, 拒绝恢复."
  fi
  if ! grep -Eq '^argo-xray-nodes-backup/nodes\.conf$' <<<"$members"; then
    die "备份归档不包含可恢复的节点配置 nodes.conf."
  fi
}

restore_project() (
  local archive="${1:-}" stage archive_copy latest nodes_source candidate=""
  require_root
  brand "${PROJECT_NAME} · 恢复节点配置" default
  subsection "恢复来源"
  key_value "默认目录" "$BACKUP_DIR"
  if [[ -z "$archive" ]]; then
    read_input "备份来源 [file/dir | ${BACKUP_DIR}]: " archive
    archive="${archive:-$BACKUP_DIR}"
  fi
  if [[ -d "$archive" ]]; then
    latest="$(find "$archive" -maxdepth 1 -type f \
      -name 'argo-xray-nodes-backup-*.tar.gz' \
      -printf '%T@ %p\n' 2>/dev/null | sort -n | tail -n1 | cut -d' ' -f2-)"
    [[ -n "$latest" ]] || die "备份目录中没有可恢复的归档: ${archive}"
    archive="$latest"
    info "使用最新备份: ${archive}"
  fi
  [[ -f "$archive" ]] || die "备份文件不存在: ${archive}"
  [[ -f "$MANAGED_FILE" ]] || die "当前 ${WORK_DIR} 缺少项目所有权标记, 拒绝恢复节点配置."
  stage="$(mktemp -d)" || die "无法创建临时恢复目录."
  trap 'rm -f -- "$candidate"; rm -rf -- "$stage"' EXIT
  archive_copy="$stage/backup.tar.gz"
  cp -- "$archive" "$archive_copy" || die "无法读取备份归档."
  info "正在校验备份归档..."
  validate_backup_archive "$archive_copy"
  mkdir -- "$stage/extracted"
  tar --no-same-owner --no-same-permissions -xzf "$archive_copy" -C "$stage/extracted" ||
    die "无法解压备份归档."
  nodes_source="$stage/extracted/argo-xray-nodes-backup/nodes.conf"
  [[ -f "$nodes_source" ]] || die "备份结构中缺少 nodes.conf."
  (NODES_CONFIG="$nodes_source"; validate_nodes_config) || die "备份节点配置无效."
  begin_config_change
  info "正在恢复节点配置..."
  if ! candidate="$(mktemp "${NODES_CONFIG}.XXXXXX")" ||
    ! install -m 600 "$nodes_source" "$candidate" ||
    ! mv -f -- "$candidate" "$NODES_CONFIG"; then
    rm -rf -- "$CONFIG_SNAPSHOT"
    die "无法写入恢复后的节点配置."
  fi
  apply_runtime_config || return 1
  printf '\n'
  green "节点配置恢复完成: ${archive}"
)

backup_restore_menu() {
  local choice
  require_root
  load_env
  brand "${PROJECT_NAME} · 备份恢复" back
  subsection "当前配置"
  key_value "节点配置" "$NODES_CONFIG"
  key_value "默认目录" "$BACKUP_DIR"
  subsection "备份操作"
  menu_item 1 "创建备份"
  menu_item 2 "恢复配置"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
    1) backup_project ;;
    2) restore_project ;;
    *) die "无效选项: ${choice:-空}(请输入 0, 1 或 2)" ;;
  esac
}

filter_journal_noise() {
  grep -Ev 'infra/conf/serial: Reading config:|common/errors: The feature (WebSocket transport|VMess|Trojan).*deprecated'
}

check_last_good() {
  local archive="$DATA_DIR/last-good.tar" file changed=0
  [[ -f "$archive" ]] || return 0
  for file in "$ENV_FILE" "$NODES_CONFIG"; do
    if ! tar -xOf "$archive" "${file##*/}" 2>/dev/null | cmp -s - "$file"; then
      state_value "${file##*/}" "与快照不符或快照不可读"
      changed=1
    fi
  done
  return "$changed"
}

doctor() {
  local errors=0 warnings=0 token_unit warp_target directory mode
  require_root
  load_env
  brand "${PROJECT_NAME} · 运行诊断"
  runtime_overview diagnostic
  key_value "节点文件" "$NODES_FILE"
  key_value "管理命令" "${COMMAND_NAME} / ${COMMAND_NAME_UPPER}"
  section "配置检查"
  check_last_good || ((warnings+=1))
  if (validate_environment && validate_nodes_config) && valid_uuid "$UUID" &&
    valid_argo_token "$ARGO_TOKEN" && [[ -n "$ARGO_DOMAIN" ]]; then
    state_value "AGX 配置" "已通过"
  else
    state_value "AGX 配置" "失败 · 字段或节点无效"
    ((errors+=1))
  fi
  if nginx -t >/dev/null 2>&1; then state_value "Nginx 配置" "已通过"
  else state_value "Nginx 配置" "失败"; ((errors+=1)); fi
  if xray_check >/dev/null 2>&1; then state_value "Xray 配置" "已通过"
  else state_value "Xray 配置" "失败"; ((errors+=1)); fi
  warp_target="${WARP_DOMAINS%%,*}"
  token_unit="/etc/systemd/system/${ARGO_SERVICE}.service"
  if valid_argo_token "$ARGO_TOKEN" && [[ -f "$token_unit" ]] &&
    grep -Fqx -- "ExecStart=${BIN_DIR}/cloudflared tunnel --edge-ip-version auto --protocol http2 --no-autoupdate run --token ${ARGO_TOKEN}" "$token_unit"; then
    state_value "Argo Token" "已通过 · 服务文件一致"
  else
    state_value "Argo Token" "失败 · 服务文件未同步"
    ((errors+=1))
  fi
  if [[ "$WARP_ENABLED" != 1 ]]; then
    state_value "WARP" "未启用 · 可选功能"
  elif ! warp_proxy_listening; then
    state_value "WARP" "失败 · 服务或端口异常"
    ((errors+=1))
  elif [[ -n "$warp_target" ]] && ! curl -fsS --socks5-hostname "127.0.0.1:${WARP_PROXY_PORT}" \
    --connect-timeout 5 --max-time 10 -o /dev/null "https://${warp_target}"; then
    state_value "WARP" "失败 · ${warp_target} 不可达"
    ((errors+=1))
  else
    state_value "WARP" "已通过 · 127.0.0.1:${WARP_PROXY_PORT}"
  fi
  for directory in "$CONFIG_DIR" "$DATA_DIR" "$SUBSCRIPTION_DIR"; do
    mode="$(stat -c '%a' "$directory" 2>/dev/null || true)"
    case "$directory:$mode" in
      "$CONFIG_DIR:700"|"$DATA_DIR:700"|"$SUBSCRIPTION_DIR:755")
        state_value "${directory##*/} 权限" "已通过 · ${mode}" ;;
      *)
        state_value "${directory##*/} 权限" "失败 · 当前 ${mode:-不存在}"
        ((errors+=1)) ;;
    esac
  done

  section "服务状态"
  health_check diagnostic || true
  errors=$((errors + HEALTH_CHECK_ERRORS))
  warnings=$((warnings + HEALTH_CHECK_WARNINGS))
  section "诊断结果"
  if ((errors)); then
    red "诊断完成 · ${errors} 个错误 · ${warnings} 个提醒"
  elif ((warnings)); then
    yellow "诊断完成 · 0 个错误 · ${warnings} 个提醒"
  else
    green "诊断完成 · 0 个错误 · 0 个提醒"
  fi
  ((errors == 0))
}

show_nodes() {
  load_env
  [[ -f "$NODES_FILE" ]] || die "节点文件不存在, 请先安装."
  validate_environment || return 1
  validate_nodes_config
  brand "${PROJECT_NAME} · 节点订阅"
  show_subscription_nodes
}

show_subscription_nodes() {
  local node tag protocol index=0 auto_url qr_type=UTF8
  auto_url="https://${ARGO_DOMAIN}/${UUID}/auto"
  if [[ "${1:-page}" == install ]]; then
    UI_TIGHT_SECTION=0 UI_LAST_WAS_LINE=0
  else
    UI_TIGHT_SECTION=1
  fi
  subsection "订阅链接"
  link_value "订阅面板" "https://${ARGO_DOMAIN}/${UUID}/"
  link_value "节点链接格式" "https://${ARGO_DOMAIN}/${UUID}/raw"
  link_value "自适应订阅" "$auto_url"
  link_value "Base64 订阅" "https://${ARGO_DOMAIN}/${UUID}/base64"
  link_value "Clash/Mihomo 订阅" "https://${ARGO_DOMAIN}/${UUID}/clash"
  link_value "Sing-box 订阅" "https://${ARGO_DOMAIN}/${UUID}/sing-box"
  if command -v qrencode >/dev/null 2>&1; then
    section "自适应 QR"
    [[ -z "$C_RESET" ]] || qr_type=ANSIUTF8
    qrencode -t "$qr_type" "$auto_url"
  fi
  section "原始节点"
  while read_node tag protocol; do
    IFS= read -r node <&3 || break
    ((index+=1))
    ((index > 1)) && printf '\n'
    printf '%s%s[%02d]%s %s%s%s %s· %s%s%s\n' \
      "$C_BOLD" "$C_BRIGHT_CYAN" "$index" "$C_RESET" "$C_BRIGHT_MAGENTA" "$tag" "$C_RESET" \
      "$C_BRIGHT_BLUE" "$C_BRIGHT_GREEN" "$(node_type_label "$protocol")" "$C_RESET"
    printf '%s%s%s\n' "$C_BRIGHT_WHITE" "$node" "$C_RESET"
  done <"$NODES_CONFIG" 3<"$NODES_FILE"
}

toggle_service() {
  local service="$1" label="$2"
  require_root
  systemctl list-unit-files "${service}.service" --no-legend 2>/dev/null | grep -q "^${service}.service" ||
    die "${label} 尚未安装."
  brand "${PROJECT_NAME} · ${label}"
  subsection "服务状态"
  state_value "$label" "$(service_status "$service")"
  if systemctl is-active --quiet "$service"; then
    info "正在停止 ${label}"
    systemctl disable --now "$service"
    green "${label} 已停止"
  else
    info "正在启动 ${label}"
    systemctl enable --now "$service"
    green "${label} 已启动"
  fi
}

manage_services() {
  local choice traffic_status
  require_root
  load_env
  brand "${PROJECT_NAME} · 服务管理" back
  subsection "项目服务"
  state_value "Argo Tunnel" "$(service_status "$ARGO_SERVICE")"
  state_value "Xray Core" "$(service_status "$CORE_SERVICE")"
  if systemctl list-unit-files "${TRAFFIC_TIMER}.timer" --no-legend 2>/dev/null | grep -q "^${TRAFFIC_TIMER}.timer"; then
    traffic_status="$(traffic_timer_status)"
  else
    traffic_status="未安装"
  fi
  state_value "流量采集" "$traffic_status"
  section "基础服务"
  state_value "Nginx" "$(service_status nginx)"
  section "服务操作"
  menu_item 1 "Argo Tunnel 启停"
  menu_item 2 "Xray Core 启停"
  menu_item 3 "重启核心服务"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
    1) toggle_service "$ARGO_SERVICE" "Argo Tunnel" ;;
    2) toggle_service "$CORE_SERVICE" "Xray Core" ;;
    3) restart_services ;;
    *) die "无效选项: ${choice:-空}(请输入 0, 1, 2 或 3)" ;;
  esac
}
sync_versions() {
  local old_argo old_core new_argo new_core core_target
  local core_stage="" argo_stage="" backup_stamp answer stage_dir update_core=0 update_argo=0
  local services=()
  require_root
  [[ -f "$ENV_FILE" ]] || die "${PROJECT_NAME} 尚未安装."
  load_env
  [[ -f "/etc/systemd/system/${ARGO_SERVICE}.service" && -f "/etc/systemd/system/${CORE_SERVICE}.service" ]] ||
    die "Argo Tunnel 或 Xray Core 服务文件不存在 · 请先执行安装"
  brand "${PROJECT_NAME} · 组件更新" back
  detect_arch
  old_argo="$(local_cloudflared_version || true)"
  old_core="$(local_xray_version || true)"
  new_core="$(get_xray_version "$old_core")"
  new_argo="$(get_cloudflared_version "$old_argo")"
  section "Argo Tunnel(cloudflared)"
  key_value "当前版本" "${old_argo:-未安装}"
  key_value "目标版本" "${new_argo:-未知}"
  if [[ "$old_argo" != "$new_argo" ]]; then
    read_input "确认更新 cloudflared? [y/N]: " answer
    is_confirmed "$answer" && update_argo=1
  else
    green "cloudflared 已是目标版本."
  fi
  section "Xray 核心"
  key_value "当前版本" "${old_core:-未安装}"
  key_value "目标版本" "${new_core:-未知}"
  if [[ "$old_core" != "$new_core" || ! -s "$BIN_DIR/geosite.dat" ]]; then
    read_input "确认更新 Xray? [y/N]: " answer
    is_confirmed "$answer" && update_core=1
  else
    green "Xray 已是目标版本."
  fi
  if [[ "$old_core" == "$new_core" && "$old_argo" == "$new_argo" && -s "$BIN_DIR/geosite.dat" ]]; then
    return 0
  fi
  if ((update_core == 0 && update_argo == 0)); then
    yellow "未选择需要更新的组件."
    return 0
  fi
  if ((update_core)); then
    stage_dir="$(mktemp -d)"
    core_stage="$stage_dir/xray"
    stage_xray "$new_core" "$core_stage"
    mv -f "${core_stage}.geosite" "$stage_dir/geosite.dat"
    if ! (BIN_DIR="$stage_dir"; xray_check "$core_stage"); then
      rm -rf -- "$stage_dir"
      return 1
    fi
  fi
  if ((update_argo)); then
    argo_stage="$(mktemp)"
    stage_cloudflared "$new_argo" "$argo_stage"
  fi
  backup_stamp="${BACKUP_DIR}/core-$(date +%Y%m%d-%H%M%S)"
  install -d -m 700 "$backup_stamp"
  core_target="$BIN_DIR/xray"
  if ((update_core)); then
    cp -a "$core_target" "$backup_stamp/"
    [[ ! -f "$BIN_DIR/geosite.dat" ]] || cp -a "$BIN_DIR/geosite.dat" "$backup_stamp/"
  fi
  ((update_argo)) && cp -a "$BIN_DIR/cloudflared" "$backup_stamp/"
  if ((update_core)); then
    install -m 755 "$core_stage" "${core_target}.new"
    install -m 644 "$stage_dir/geosite.dat" "$BIN_DIR/geosite.dat.new"
    mv -f "${core_target}.new" "$core_target"
    mv -f "$BIN_DIR/geosite.dat.new" "$BIN_DIR/geosite.dat"
    rm -rf -- "$stage_dir"
    services+=("$CORE_SERVICE")
  fi
  if ((update_argo)); then
    install -m 755 "$argo_stage" "${BIN_DIR}/cloudflared.new"
    mv -f "${BIN_DIR}/cloudflared.new" "$BIN_DIR/cloudflared"
    services+=("$ARGO_SERVICE")
  fi
  rm -f "$core_stage" "$argo_stage"
  if systemctl restart "${services[@]}" &&
    wait_for_services "${services[@]}" && xray_check; then
    rm -rf "$backup_stamp"
    printf '\n'
    ((update_argo)) && green "cloudflared 已更新: ${old_argo:-无} → ${new_argo}"
    ((update_core)) && green "Xray 已更新: ${old_core:-无} → ${new_core}"
    return 0
  else
    red "更新后验证失败, 正在自动回滚."
    if ((update_core)); then
      install -m 755 "$backup_stamp/$(basename "$core_target")" "$core_target"
      if [[ -f "$backup_stamp/geosite.dat" ]]; then
        install -m 644 "$backup_stamp/geosite.dat" "$BIN_DIR/geosite.dat"
      else
        rm -f "$BIN_DIR/geosite.dat"
      fi
    fi
    ((update_argo)) && install -m 755 "$backup_stamp/cloudflared" "$BIN_DIR/cloudflared"
    systemctl restart "${services[@]}" || true
    wait_for_services "${services[@]}" || true
    die "组件已回滚到更新前版本, 请查看 journalctl."
  fi
}

manage_bbr() (
  local answer script
  require_root
  command -v curl >/dev/null 2>&1 || die "缺少 curl, 无法启动 BBR/内核管理脚本."
  brand "${PROJECT_NAME} · 系统工具" default
  section "第三方工具"
  link_value "Linux-NetSpeed" "https://github.com/ylx2016/Linux-NetSpeed"
  section "风险提示"
  yellow "第三方脚本不属于 ${PROJECT_NAME}"
  yellow "可能修改 Linux 内核, 网络参数或系统磁盘"
  read_input "确认启动第三方系统脚本? [y/N]: " answer
  is_confirmed "$answer" || { yellow "已取消启动 · 系统未变更"; return 0; }
  info "启动第三方系统脚本"
  script="$(mktemp)" || return 1
  trap 'rm -f -- "$script"' EXIT
  curl -fsSL --retry 3 --connect-timeout 10 --max-time 90 \
    https://raw.githubusercontent.com/ylx2016/Linux-NetSpeed/master/tcp.sh -o "$script" ||
    die "第三方系统脚本下载失败."
  bash "$script"
)

restart_services() {
  require_root
  load_env
  brand "${PROJECT_NAME} · 核心服务重启"
  subsection "重启范围"
  key_value "重启服务" "Nginx · Xray Core · Argo Tunnel"
  info "正在重启核心服务"
  systemctl daemon-reload
  reload_origin
  systemctl restart "$CORE_SERVICE" "$ARGO_SERVICE"
  wait_for_services || die "服务未就绪, 请运行 agx -x 检查."
  green "核心服务已重启"
}

purge_installed_packages() {
  local package installed=()
  for package in "$@"; do
    dpkg-query -W -f='${Status}' "$package" 2>/dev/null |
      grep -q '^install ok installed$' && installed+=("$package")
  done
  ((${#installed[@]} > 0)) || return 0
  apt-get -o DPkg::Lock::Timeout=180 purge -y "${installed[@]}"
}

uninstall_project() {
  local command_link target answer resolved_work_dir remove_nginx=0 remove_warp=0 remove_tools=0
  require_root
  [[ -f "$MANAGED_FILE" ]] || die "缺少项目所有权标记, 拒绝自动卸载; 请人工核对 ${WORK_DIR}."
  resolved_work_dir="$(readlink -f "$WORK_DIR" 2>/dev/null || true)"
  [[ "$resolved_work_dir" == "$WORK_DIR" ]] ||
    die "项目目录解析结果异常, 拒绝递归删除: ${WORK_DIR}"
  brand "${PROJECT_NAME} · 项目卸载" cancel
  section "将删除"
  menu_hint "${PROJECT_NAME} 服务"
  menu_hint "Xray / cloudflared 项目文件"
  menu_hint "Nginx 项目配置"
  menu_hint "项目配置与统计数据"
  section "默认保留"
  menu_hint "系统 Nginx"
  menu_hint "Cloudflare WARP"
  menu_hint "第三方 BBR / 内核配置"
  printf '\n'
  read_input "输入 REMOVE 确认卸载: " answer
  [[ "$answer" == REMOVE ]] || { yellow "已取消卸载 · 项目未变更"; return 0; }
  if [[ -e "${PEER_ENV_FILE%/config/*}/managed" || -e "$PEER_ENV_FILE" || -e /etc/nginx/conf.d/argo-singbox.conf ]]; then
    info "检测到 Argo-Singbox, 保留共享的 Nginx, WARP 和通用工具."
  else
    if command -v nginx >/dev/null 2>&1 ||
      dpkg-query -W -f='${Status}' nginx 2>/dev/null | grep -q 'install ok installed'; then
      read_input "确认同时卸载 Nginx (可能被其他网站使用)? [y/N]: " answer
      is_confirmed "$answer" && remove_nginx=1
    fi
    if command -v warp-cli >/dev/null 2>&1 ||
      dpkg-query -W -f='${Status}' cloudflare-warp 2>/dev/null | grep -q 'install ok installed' ||
      [[ -e /etc/apt/sources.list.d/cloudflare-client.list ||
        -e /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg ]]; then
      read_input "确认同时卸载 Cloudflare WARP 客户端, 注册与软件源? [y/N]: " answer
      is_confirmed "$answer" && remove_warp=1
    fi
    read_input "确认同时卸载 curl 等通用工具 (可能被其他程序使用)? [y/N]: " answer
    is_confirmed "$answer" && remove_tools=1
  fi

  systemctl disable --now "${TRAFFIC_TIMER}.timer" "$TRAFFIC_SERVICE" "$CORE_SERVICE" "$ARGO_SERVICE" 2>/dev/null || true
  systemctl clean --what=state "${TRAFFIC_TIMER}.timer" 2>/dev/null || true
  rm -f "/etc/systemd/system/${CORE_SERVICE}.service" "/etc/systemd/system/${ARGO_SERVICE}.service" \
    "/etc/systemd/system/${TRAFFIC_SERVICE}.service" "/etc/systemd/system/${TRAFFIC_TIMER}.timer"
  rm -f "$NGINX_CONFIG"
  for command_link in "/usr/local/bin/${COMMAND_NAME}" "/usr/local/bin/${COMMAND_NAME_UPPER}"; do
    [[ -L "$command_link" ]] || continue
    target="$(readlink -f "$command_link" 2>/dev/null || true)"
    [[ "$target" == "$LOCAL_SCRIPT" ]] && rm -f "$command_link"
  done
  rm -rf "$resolved_work_dir"

  if ((remove_warp)); then
    warp-cli --accept-tos disconnect >/dev/null 2>&1 || true
    warp-cli --accept-tos registration delete >/dev/null 2>&1 || true
    systemctl disable --now warp-svc 2>/dev/null || true
    purge_installed_packages cloudflare-warp >/dev/null 2>&1 ||
      yellow "cloudflare-warp 软件包卸载失败, 请手工检查."
    rm -f /etc/apt/sources.list.d/cloudflare-client.list \
      /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg
  fi
  if ((remove_nginx)); then
    systemctl disable --now nginx 2>/dev/null || true
    purge_installed_packages nginx nginx-common nginx-core nginx-full nginx-light >/dev/null 2>&1 ||
      yellow "Nginx 软件包卸载失败, 请手工检查."
  else
    systemctl reload nginx 2>/dev/null || true
  fi
  if ((remove_tools)); then
    purge_installed_packages curl ca-certificates openssl tar unzip qrencode jq sqlite3 gnupg >/dev/null 2>&1 ||
      yellow "部分通用工具卸载失败, 请手工检查."
  fi
  systemctl daemon-reload
  green "${PROJECT_NAME} 已卸载"
  exit 0
}

load_language() {
  local stored
  if [[ -r "${CONFIG_DIR}/language" ]]; then
    IFS= read -r stored <"${CONFIG_DIR}/language" || true
    stored="${stored%$'\r'}"
    case "${stored:-}" in en|zh) UI_LANGUAGE="$stored" ;; esac
  fi
  case "$UI_LANGUAGE" in en) load_ui_dictionary ;; zh) ;; *) UI_LANGUAGE=zh ;; esac
}
configure_language() {
  local choice temp previous="$UI_LANGUAGE"
  require_root
  brand "${PROJECT_NAME} · 语言设置" default
  menu_item 1 "English"
  menu_item 2 "简体中文(默认)"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in 1) UI_LANGUAGE=en ;; 2) UI_LANGUAGE=zh ;; *) die "无效选项" ;; esac
  [[ "$UI_LANGUAGE" != "$previous" ]] || return 0
  install -d -m 700 "$CONFIG_DIR"
  temp="$(mktemp "${CONFIG_DIR}/language.XXXXXX")"
  printf '%s\n' "$UI_LANGUAGE" >"$temp"
  if [[ -f "$ENV_FILE" && -f "$SUB_FILE" && -d "$SUBSCRIPTION_DIR" ]]; then
    load_env
    if ! write_subscription_panel; then
      rm -f -- "$temp"
      UI_LANGUAGE="$previous"
      die "订阅面板生成失败."
    fi
  fi
  chmod 600 "$temp"
  mv -f -- "$temp" "${CONFIG_DIR}/language"
  green "语言设置已保存"
}
record_script_run() {
  local response mode="${1:-hit}" value_pattern
  ((SCRIPT_RUNS_REQUESTED == 0)) || return 0
  SCRIPT_RUNS_REQUESTED=1
  command -v curl >/dev/null 2>&1 || return 0
  # /hit 有副作用: 限时单次请求, 不重试, 避免响应丢失后重复计数.
  if response="$(curl -fsS --connect-timeout 2 --max-time 3 \
    "${SCRIPT_STATS_URL}/${mode}/${SCRIPT_STATS_NAMESPACE}/${SCRIPT_STATS_KEY}" 2>/dev/null)"; then
    value_pattern='^[[:space:]]*\{[[:space:]]*"value"[[:space:]]*:[[:space:]]*(0|[1-9][0-9]*)[[:space:]]*\}[[:space:]]*$'
    [[ "$response" =~ $value_pattern ]] && SCRIPT_RUNS_TOTAL="${BASH_REMATCH[1]}"
  fi
  return 0
}
show_script_runs() {
  local UI_LABEL_WIDTH=12
  ((SCRIPT_RUNS_REQUESTED == 1 && SCRIPT_RUNS_SHOWN == 0)) || return 0
  SCRIPT_RUNS_SHOWN=1
  if [[ -n "$SCRIPT_RUNS_TOTAL" ]]; then
    key_value "脚本统计" "Executed ${SCRIPT_RUNS_TOTAL} times"
  else
    key_value "脚本统计" "Unavailable"
  fi
}

runtime_overview() {
  if [[ "${1:-full}" == diagnostic ]]; then
    subsection "状态报告"
  else
    subsection "运行状态"
    state_value "Argo Tunnel" "$(service_status "$ARGO_SERVICE")"
    state_value "Xray Core" "$(service_status "$CORE_SERVICE")"
    state_value "流量采集" "$(traffic_timer_status)"
    state_value "WARP 分流" "$(warp_status)"
  fi
  state_value "节点概览" "$(node_overview)"
  if [[ -n "$ARGO_DOMAIN" ]]; then
    key_value "Argo 域名" "$ARGO_DOMAIN"
    endpoint_value "优选入口" "$SERVER" "$SERVER_PORT"
    key_value "Argo 回源" "127.0.0.1:${ORIGIN_PORT}"
  fi
  show_public_ips
  show_traffic_summary
  key_value "运行内存" "$(runtime_memory_usage)"
  component_version_value
}

menu() {
  local choice
  load_env
  control_panel
  runtime_overview
  ui_line
  brand "${PROJECT_NAME} · 控制中心" main
  UI_TIGHT_SECTION=1
  section "常用操作"
  menu_item 1 "节点订阅" "${COMMAND_NAME} -n"
  menu_item 2 "配置中心" "${COMMAND_NAME} -c"
  menu_item 3 "服务管理" "${COMMAND_NAME} -a"
  section "运行观测"
  menu_item 4 "流量统计" "${COMMAND_NAME} -t"
  menu_item 5 "运行诊断" "${COMMAND_NAME} -x"
  section "系统维护"
  menu_item 6 "组件更新" "${COMMAND_NAME} -v"
  menu_item 7 "备份恢复" "${COMMAND_NAME} -k"
  menu_item 8 "系统工具" "${COMMAND_NAME} -b"
  section "项目管理"
  menu_item 9 "项目安装" "${COMMAND_NAME} -i"
  menu_item 10 "项目卸载" "${COMMAND_NAME} -u"
  menu_item 11 "语言设置" "${COMMAND_NAME} -l"
  menu_item 12 "配置维护" "${COMMAND_NAME} -r"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
    1) show_nodes ;;
    2) manage_config ;;
    3) manage_services ;;
    4) traffic_statistics_menu ;;
    5) doctor ;;
    6) sync_versions ;;
    7) backup_restore_menu ;;
    8) manage_bbr ;;
    9) install_menu ;;
    10) uninstall_project ;;
    11) configure_language ;;
    12) config_maintenance ;;
    *) die "无效选项: ${choice:-空}(请输入 0 到 12)" ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  case "${1:-}" in
    -[RLNACTXIFVKBU]) option="${1,,}"; shift; set -- "$option" "$@" ;;
  esac
  if [[ "${1:-}" == --traffic-collect ]]; then
    traffic_collect
    exit
  fi
  ui_clear_screen
  trap 'printf "\n"' EXIT
  load_language
  case "${1:-}" in
    -i)
      case "${2:-}" in
        --online-refreshed) record_script_run get ;;
        *) record_script_run ;;
      esac
      ;;
    ""|-r|-l|-n|-a|-c|-t|-x|-f|-v|-k|-b) record_script_run ;;
  esac
  case "${1:-}" in
    -r) config_maintenance ;;
    -l) configure_language ;;
    -f)
      [[ -n "${2:-}" && -z "${3:-}" ]] || die "用法: agx -f /path/to/argo-xray.env"
      import_configuration "$2"
      ;;
    -n) show_nodes ;;
    -a) manage_services ;;
    -c) manage_config ;;
    -t) traffic_statistics_menu ;;
    -x) doctor ;;
    -i)
      if [[ "${2:-}" == "--online-refreshed" ]]; then
        install_project local
      elif [[ "${2:-}" == -[fF] && -n "${3:-}" && -z "${4:-}" ]]; then
        install_project local "$3"
      elif [[ -n "${2:-}" ]]; then
        die "未知安装参数: ${2}"
      else
        install_menu
      fi
      ;;
    -v) sync_versions ;;
    -k)
      [[ -z "${2:-}" ]] || die "-k 仅打开节点备份与恢复菜单, 不接受文件路径参数."
      backup_restore_menu
      ;;
    -b) manage_bbr ;;
    -u) uninstall_project ;;
    "") menu ;;
    *) die "未知参数. 可用参数: -r, -n, -a, -c, -t, -x, -i, -v, -k, -b, -u, -l, -f." ;;
  esac
fi
