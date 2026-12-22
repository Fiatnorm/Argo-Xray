#!/usr/bin/env bash
set -Eeuo pipefail
export NO_COLOR=1 TERM=dumb
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/argo-xray.sh"

stage="$(mktemp -d)"
trap 'rm -rf -- "$stage"' EXIT
CONFIG_DIR="$stage/config" DATA_DIR="$stage/data" SUBSCRIPTION_DIR="$stage/subscriptions" BIN_DIR="$stage/bin"
ENV_FILE="$CONFIG_DIR/argo-xray.env" NODES_CONFIG="$CONFIG_DIR/nodes.conf" XRAY_CONFIG="$CONFIG_DIR/xray.json"
PEER_ENV_FILE="$stage/peer.env"
NODES_FILE="$DATA_DIR/nodes.txt" SUB_FILE="$SUBSCRIPTION_DIR/subscription.txt"
SUB_BASE64_FILE="$SUBSCRIPTION_DIR/subscription.base64" SUB_CLASH_FILE="$SUBSCRIPTION_DIR/subscription.clash.yaml"
SUB_SING_BOX_FILE="$SUBSCRIPTION_DIR/subscription.sing-box.json" SUB_AUTO_QR_FILE="$SUBSCRIPTION_DIR/subscription.auto.svg"
ensure_project_layout() { mkdir -p "$CONFIG_DIR" "$DATA_DIR" "$SUBSCRIPTION_DIR"; }
ensure_project_layout
mkdir -p "$BIN_DIR"
OUTBOUND_IP_FAMILY=ipv4
load_env
[[ "$SERVER:$SERVER_PORT:$ORIGIN_PORT:$WARP_PROXY_PORT" == saas.sin.fan:443:8080:40000 ]]
UUID=11111111-1111-4111-8111-111111111111 ARGO_DOMAIN=tunnel.example.com ARGO_TOKEN=test-token
WARP_ENABLED=1 WARP_DOMAINS=example.com WARP_IP_FAMILY=ipv4
UI_LANGUAGE=zh
prompt_install_values >"$stage/first-install" <<'EOF'





EOF
grep -Fq 'Argo 回源端口 [8080]' "$stage/first-install"
grep -Fq '优选入口 [saas.sin.fan:443]' "$stage/first-install"
ensure_nodes_config
mkdir -p "$stage/argo-xray-nodes-backup" "$stage/argofusion-nodes-backup"
cp "$NODES_CONFIG" "$stage/argo-xray-nodes-backup/nodes.conf"
cp "$NODES_CONFIG" "$stage/argofusion-nodes-backup/nodes.conf"
tar -C "$stage" -czf "$stage/current.tar.gz" argo-xray-nodes-backup
tar -C "$stage" -czf "$stage/foreign.tar.gz" argofusion-nodes-backup
validate_backup_archive "$stage/current.tar.gz"
if (validate_backup_archive "$stage/foreign.tar.gz" >/dev/null 2>&1); then exit 1; fi
printf "%s\n" "SERVER=entry.example.com" "SERVER_PORT=8443" >"$ENV_FILE"
load_env
prompt_install_values >"$stage/reinstall" <<'EOF'




9080
EOF
grep -Fq 'Argo 回源端口 [8080]' "$stage/reinstall"
grep -Fq '优选入口 [entry.example.com:8443]' "$stage/reinstall"
[[ "$ORIGIN_PORT" == 9080 && "$SERVER:$SERVER_PORT" == entry.example.com:8443 ]]
ORIGIN_PORT=8080
sed -i '/^AGX-Vm|/s#|$#|socks5://user:pass@127.0.0.1:50080#' "$NODES_CONFIG"
if [[ -z "${XRAY_TEST_BINARY:-}" ]]; then
  printf 'test asset\n' >"$BIN_DIR/geosite.dat"
  xray_check() { jq empty "$2"; }
else
  cp "$XRAY_TEST_GEOSITE" "$BIN_DIR/geosite.dat"
fi
set_node_warp_rule AGX-Vm "$(normalize_node_warp_rule ipv6 private.test openai)"
set_node_warp_rule AGX-Tr "$(normalize_node_warp_rule ipv4 all '')"
write_xray_config "$XRAY_CONFIG" "${XRAY_TEST_BINARY:-}"
jq -e '
  [.inbounds[].protocol] == ["vless","vmess","trojan","vless","shadowsocks"] and
  [.routing.rules[] | select(.domain == ["domain:example.com"]) | .inboundTag[0]] == ["AGX-Vl","AGX-Xh","AGX-Sh"] and
  any(.routing.rules[]; .inboundTag == ["AGX-Vm"] and .domain == ["domain:private.test","geosite:openai"] and .outboundTag == "warp-ipv6") and
  any(.routing.rules[]; .inboundTag == ["AGX-Vm"] and .outboundTag == "socks-AGX-Vm" and (has("domain") | not)) and
  any(.routing.rules[]; .inboundTag == ["AGX-Tr"] and .network == "tcp,udp" and .outboundTag == "warp") and
  any(.outbounds[]; .tag == "warp-ipv6" and .targetStrategy == "ForceIPv6" and .settings.servers[0].port == 40000) and
  any(.outbounds[]; .tag == "warp" and .targetStrategy == "ForceIPv4" and .settings.servers[0].port == 40000)
' "$XRAY_CONFIG" >/dev/null
if [[ -n "${AGX_TEST_OUTPUT_DIR:-}" ]]; then
  mkdir -p "$AGX_TEST_OUTPUT_DIR"
  cp "$XRAY_CONFIG" "$AGX_TEST_OUTPUT_DIR/node-warp.json"
fi
save_env
WARP_NODE_RULES=""
load_config_file "$ENV_FILE"
[[ "$(node_warp_rule AGX-Vm)" == ipv6:private.test:openai ]]
printf "WARP_ENABLED='1'\nWARP_PROXY_PORT='40001'\n" >"$PEER_ENV_FILE"
[[ $(peer_warp_port) == 40001 ]]
if (validate_shared_warp_port >/dev/null 2>&1); then exit 1; fi
WARP_PROXY_PORT=40001 validate_shared_warp_port
rm -f "$PEER_ENV_FILE"
printf 'ARGO_TOKEN=$(printf unexpected >%s)\n' "$stage/executed" >"$stage/invalid.env"
if (ENV_FILE="$stage/invalid.env"; load_env >/dev/null 2>&1); then exit 1; fi
[[ ! -e "$stage/executed" ]]
(
  geojs_log="$stage/geojs-calls"
  ip() {
    case "$1" in
      -4)
        [[ "${TEST_IPV4_ROUTED:-1}" == 1 ]] || return 2
        printf '1.1.1.1 via 192.0.2.1 dev eth0 src 192.0.2.2\n'
        ;;
      -6)
        [[ "${TEST_IPV6_ROUTED:-0}" == 1 ]] || return 2
        printf '2606:4700:4700::1111 dev eth0 src 2001:db8::2\n'
        ;;
    esac
  }
  curl() {
    printf '%s\n' "$*" >>"$geojs_log"
    case "$1" in
      -4fsS)
        [[ "${TEST_IPV4_REPLIES:-1}" == 1 ]] || return 28
        printf '{"ip":"192.0.2.2","country_code":"US"}'
        ;;
      -6fsS) return 28 ;;
    esac
  }
  show_public_ips >"$stage/ip-view"
  grep -Eq 'VPS IPv6 +未检测到可用路由' "$stage/ip-view"
  grep -Fq -- '--interface 192.0.2.2' "$geojs_log"
  if grep -q -- '^-6' "$geojs_log"; then exit 1; fi
  PUBLIC_IPS_DETECTED=0 TEST_IPV6_ROUTED=1
  show_public_ips >"$stage/ip-view"
  grep -Eq 'VPS IPv6 +GeoJS 查询失败 · 未确认出口' "$stage/ip-view"
  grep -Fq -- '--interface 2001:db8::2' "$geojs_log"
  PUBLIC_IPS_DETECTED=0 TEST_IPV4_ROUTED=0
  : >"$geojs_log"
  show_public_ips >"$stage/ip-view"
  grep -Eq 'VPS IPv4 +未检测到可用路由' "$stage/ip-view"
  if grep -q -- '^-4' "$geojs_log"; then exit 1; fi
  PUBLIC_IPS_DETECTED=0 TEST_IPV4_ROUTED=1 TEST_IPV4_REPLIES=0
  show_public_ips >"$stage/ip-view"
  grep -Eq 'VPS IPv4 +GeoJS 查询失败 · 未确认出口' "$stage/ip-view"
  grep -Fq -- '--interface 192.0.2.2' "$geojs_log"
)
(
  require_root() { :; }
  load_env() { :; }
  ensure_nodes_config() { :; }
  import_configuration() { printf 'ACTION_IMPORT'; }
  configure_node_egress() { printf 'ACTION_EGRESS'; }
  configure_client_fingerprint() { printf 'ACTION_FINGERPRINT'; }
  for action in '10:IMPORT' '11:EGRESS' '12:FINGERPRINT'; do
    output="$(manage_config <<<"${action%:*}")"
    [[ "$output" == *"ACTION_${action#*:}"* ]]
  done
)
(
  CONFIG_SNAPSHOT="$(mktemp -d "$stage/spacing.XXXXXX")"
  CONFIG_SNAPSHOT_FILES=()
  write_xray_config() { return 1; }
  load_env() { :; }
  read_input '最终输入: ' reply <<< yes
  apply_runtime_config || :
) >"$stage/spacing-output" 2>&1
awk '/最终输入/ {prompt = NR} /应用配置/ {matched = NR == prompt + 2 && previous == ""} {previous = $0} END {exit !matched}' \
  "$stage/spacing-output"
begin_config_change() { :; }
apply_runtime_config() { write_xray_config "$XRAY_CONFIG" "${XRAY_TEST_BINARY:-}"; }
detect_public_ips() { :; }
configure_node_warp >/dev/null <<'EOF'
AGX-Vm
4
EOF
jq -e '
  any(.routing.rules[]; .inboundTag == ["AGX-Vm"] and .domain == ["domain:example.com"] and .outboundTag == "warp") and
  all(.routing.rules[]; .outboundTag != "warp-ipv6")
' "$XRAY_CONFIG" >/dev/null
if [[ -n "${AGX_TEST_OUTPUT_DIR:-}" ]]; then
  cp "$XRAY_CONFIG" "$AGX_TEST_OUTPUT_DIR/node-warp-restored.json"
fi
# Disabled global and node menus reject changes before prompting.
for menu_option in {2..6}; do
  if (WARP_ENABLED=0; configure_warp <<<"$menu_option") >"$stage/warp-disabled" 2>&1; then exit 1; fi
  grep -Fq '请先启用 WARP 分流.' "$stage/warp-disabled"
done

# A retained WARP listener is reusable, but mixed or foreign ownership is a conflict.
systemctl() {
  case "$*" in
    'is-active --quiet warp-svc') return 0 ;;
    'show warp-svc -p MainPID --value') printf '42\n' ;;
    *) return 1 ;;
  esac
}
ss() { if [[ "$*" == '-lntpH sport = :40001' ]]; then printf '%s' "$test_listeners"; fi; }
test_listeners=""
WARP_PROXY_PORT=40001 check_warp_proxy_port
if WARP_PROXY_PORT=40001 warp_proxy_listening; then exit 1; fi
test_listeners='LISTEN 0 128 127.0.0.1:40001 0.0.0.0:* users:(("warp-svc",pid=42,fd=9))'
WARP_PROXY_PORT=40001 check_warp_proxy_port
WARP_PROXY_PORT=40001 warp_proxy_listening
loopback_listeners="$test_listeners"
test_listeners="${test_listeners/127.0.0.1/0.0.0.0}"
if WARP_PROXY_PORT=40001 warp_proxy_listening; then exit 1; fi
test_listeners="$loopback_listeners"
mkdir "$stage/warp-disabled-snapshot"
printf "WARP_ENABLED='0'\nWARP_PROXY_PORT='40001'\n" >"$stage/warp-disabled-snapshot/${ENV_FILE##*/}"
WARP_PROXY_PORT=40001 check_changed_listeners "$stage/warp-disabled-snapshot"
test_listeners+=$'\nLISTEN 0 128 [::]:40001 [::]:* users:(("other",pid=420,fd=9))'
if WARP_PROXY_PORT=40001 warp_proxy_listening; then exit 1; fi
if WARP_PROXY_PORT=40001 check_warp_proxy_port >"$stage/warp-port" 2>&1; then exit 1; fi
grep -Fq '配置所需的本地端口已被占用: 40001' "$stage/warp-port"
unset -f systemctl ss

# New node policies start empty, even when both types of global rule are configured.
WARP_IP_FAMILY=ipv6 WARP_GEOSITES=google
detect_public_ips() { :; }
configure_node_warp >"$stage/warp-menu" <<'EOF'
AGX-Vl



EOF
grep -Eq '^AGX-Vl.*全局$' "$stage/warp-menu"
awk '
  /^▸ 选择节点/ {selection = previous == ""}
  /^◆ .*AGX-Vl WARP 配置 +Enter · 默认 \| 0 · 退出$/ {title = selection && previous == ""}
  /^▸ 设置独立规则/ {configuration = title}
  {previous = $0}
  END {exit !configuration}
' "$stage/warp-menu"
if grep -Eq '请选择:|^ *1 +设置独立规则' "$stage/warp-menu"; then exit 1; fi
grep -Fq 'All 匹配全部目标网站，None 取消.' "$stage/warp-menu"
grep -Fq 'WARP 出口 [warp-IPv4 / warp-IPv6; 默认 warp-IPv4]:' "$stage/warp-menu"
[[ "$(node_warp_rule 'AGX-Vl')" == ipv4:: ]]
[[ "$WARP_DOMAINS" == example.com && "$WARP_GEOSITES" == google && "$WARP_IP_FAMILY" == ipv6 ]]
WARP_IP_FAMILY=ipv4 WARP_GEOSITES=""
configure_node_warp >"$stage/warp-domains" <<'EOF'
AGX-Vl
1
1
extra.test
EOF
grep -Eq '^◆ .*AGX-Vl WARP 域名 +Enter · 默认 \| 0 · 退出$' "$stage/warp-domains"
grep -Eq '^节点标签 +AGX-Vl$' "$stage/warp-domains"
grep -Eq '^WARP 状态 +独立$' "$stage/warp-domains"
configure_node_warp >"$stage/warp-geosite" <<'EOF'
AGX-Vl
2
1
openai
EOF
grep -Eq '^◆ .*AGX-Vl WARP geosite +Enter · 默认 \| 0 · 退出$' "$stage/warp-geosite"
configure_node_warp >"$stage/warp-egress" <<'EOF'
AGX-Vl
3
2
EOF
grep -Eq '^◆ .*AGX-Vl WARP 出口 +Enter · 默认 \| 0 · 退出$' "$stage/warp-egress"
[[ "$(node_warp_rule 'AGX-Vl')" == ipv6:extra.test:openai ]]
configure_node_warp >/dev/null <<'EOF'
AGX-Vl
2
2
openai
EOF
[[ "$(node_warp_rule 'AGX-Vl')" == ipv6:extra.test: ]]
configure_node_warp >"$stage/warp-menu" <<'EOF'
AGX-Vl
1
1
aLl
EOF
grep -Eq '^AGX-Vl.*独立$' "$stage/warp-menu"
[[ "$(node_warp_rule 'AGX-Vl')" == ipv6:all: && "$WARP_DOMAINS" == example.com ]]
configure_node_warp >/dev/null <<'EOF'
AGX-Vl
1
1
 NoNe
EOF
[[ "$(node_warp_rule 'AGX-Vl')" == ipv6:: ]]
configure_node_warp >/dev/null <<'EOF'
AGX-Vl
4
EOF
[[ -z "$(node_warp_rule 'AGX-Vl')" ]]
configure_node_warp >/dev/null <<'EOF'
AGX-Vl
All


EOF
[[ "$(node_warp_rule 'AGX-Vl')" == ipv4:all: ]]
configure_node_warp >/dev/null <<'EOF'
AGX-Vl
1
2
None
EOF
[[ "$(node_warp_rule 'AGX-Vl')" == ipv4:: ]]
configure_node_warp >/dev/null <<'EOF'
AGX-Vl
4
EOF
[[ -z "$(node_warp_rule 'AGX-Vl')" ]]
brand 'WARP geosite' default 'Long-node-label-1234567890' >"$stage/long-title"
grep -Eq '^◆ .*Long-node-label-1234567890 WARP geosite +Enter · 默认 \| 0 · 退出$' "$stage/long-title"
(
  WARP_ENABLED=0 WARP_IP_FAMILY=ipv6
  apply_runtime_config() { printf 'APPLIED:%s:%s:%s\n' "$WARP_ENABLED" "$WARP_IP_FAMILY" "$2"; }
  configure_warp >"$stage/warp-enable" <<'EOF'
1




EOF
  grep -Fq 'APPLIED:1:ipv4:prompt' "$stage/warp-enable"
  WARP_ENABLED=0
  configure_warp >"$stage/warp-enable" <<'EOF'
1



warp-IPv6
EOF
  grep -Fq 'APPLIED:1:ipv6:prompt' "$stage/warp-enable"
)

set_node_warp_rule AGX-Vm ipv6:private.test:
traffic_rename_tag() { :; }
edit_node_profile >/dev/null <<'EOF'
AGX-Vm
AGX-Edited




EOF
[[ $(node_warp_rule AGX-Edited) == ipv6:private.test: ]]
[[ -z $(node_warp_rule AGX-Vm) ]]
if (normalize_node_warp_rule ipv4 'all,example.com' '' >/dev/null 2>&1); then exit 1; fi
if valid_node_outbound 'socks5://proxy.example.com:1080'; then exit 1; fi
if ! valid_node_outbound 'http://user:pass@proxy.example.com:8080'; then exit 1; fi
for scheme in http socks5; do
  proxy="$scheme://user:pass@proxy.example.com:8080"
  [[ "$(parse_node_proxy "$proxy/")" == "$(parse_node_proxy "$proxy")" ]]
  if valid_node_outbound "$proxy//" || valid_node_outbound "$proxy/path"; then exit 1; fi
done
(
  detect_public_ips() { PUBLIC_IPV4=192.0.2.2 PUBLIC_IPV6=2001:db8::2; }
  select_node_egress '' <<<''
) >"$stage/egress-hints"
grep -Eq '^  • IPv4 出口 +192\.0\.2\.2$' "$stage/egress-hints"
grep -Eq '^  • IPv6 出口 +2001:db8::2$' "$stage/egress-hints"
qrencode() { [[ "$3" == -o ]] && printf '<svg/>\n' >"$4"; }
generate_nodes
NGINX_CONFIG="$stage/argo-xray.conf"
nginx() { :; }
write_nginx_config
[[ "$(grep -Fc 'add_header Profile-Title "base64:QXJnby1YcmF5";' "$NGINX_CONFIG")" == 5 ]]
[[ "$(grep -Fc 'add_header Profile-Update-Interval 24;' "$NGINX_CONFIG")" == 5 ]]
grep -Fq '<title>AGX Subscription</title>' "$SUBSCRIPTION_DIR/index.html"
[[ "$(grep -o 'class="download file-qr"' "$SUBSCRIPTION_DIR/index.html" | wc -l)" == 5 ]]
for route in raw auto base64 clash sing-box; do
  grep -Fq "location = /${UUID}/$route-qr.svg {" "$NGINX_CONFIG"
  grep -Fq '<svg' "$SUBSCRIPTION_DIR/subscription.$route.svg"
done
[[ $(wc -l <"$NODES_FILE") == 5 ]]
jq empty "$SUB_SING_BOX_FILE"
grep -Fq 'mux%3D0' "$NODES_FILE"
grep -Fq 'plugin-opts: {mux: false,' "$SUB_CLASH_FILE"
grep -Fq 'mux=0;mode=websocket;' "$SUB_SING_BOX_FILE"
[[ $(UI_LANGUAGE=en ui_text '节点 WARP 设置') == 'Node WARP settings' ]]
[[ $(UI_LANGUAGE=zh ui_text '节点 WARP 设置') == '节点 WARP 设置' && -z "$C_RESET" ]]

# The online launcher and its refreshed child each install with their own EXIT trap.
require_root() { :; }
assert_command_names_available() { :; }
assert_service_names_available() { :; }
control_panel() { :; }
fetch_latest_installer() { printf 'printf "FINAL ONLINE\\n\\n"\n' >"$1"; }
(
  trap 'printf "\n"' EXIT
  install_project online
) >"$stage/online-output"
printf 'FINAL ONLINE\n\n' >"$stage/online-expected"
tail -n2 "$stage/online-output" | cmp -s "$stage/online-expected" -
printf 'AGX node WARP smoke test passed\n'
