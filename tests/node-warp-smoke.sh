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
[[ "$SERVER:$SERVER_PORT:$ORIGIN_PORT:$WARP_PROXY_PORT" == jsdelivr.com:443:8080:40000 ]]
UUID=11111111-1111-4111-8111-111111111111 ARGO_DOMAIN=tunnel.example.com ARGO_TOKEN=test-token
WARP_ENABLED=1 WARP_DOMAINS=example.com WARP_IP_FAMILY=ipv4
UI_LANGUAGE=zh
prompt_install_values >"$stage/first-install" <<'EOF'





EOF
grep -Fq 'Argo 回源端口 [8080]' "$stage/first-install"
grep -Fq '优选入口 [jsdelivr.com:443]' "$stage/first-install"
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
sed -i '/^AGX-Vm|/s#||global#|socks5://user:pass@127.0.0.1:50080|global#' "$NODES_CONFIG"
if [[ -z "${XRAY_TEST_BINARY:-}" ]]; then
  printf 'test asset\n' >"$BIN_DIR/geosite.dat"
  xray_check() { jq empty "$2"; }
else
  cp "$XRAY_TEST_GEOSITE" "$BIN_DIR/geosite.dat"
fi
sed -i '2s/|global|||$/|custom|private.test|openai|warp:ipv6/;3s/|global|||$/|custom|all||warp:ipv4/' "$NODES_CONFIG"
write_xray_config "$XRAY_CONFIG" "${XRAY_TEST_BINARY:-}"
jq -e '
  [.inbounds[].protocol] == ["vless","vmess","trojan","vless","shadowsocks"] and
  [.routing.rules[] | select(.domain == ["domain:example.com"]) | .inboundTag[0]] == ["AGX-Vl","AGX-Xh","AGX-Sh"] and
  any(.routing.rules[]; .inboundTag == ["AGX-Vm"] and .domain == ["domain:private.test","geosite:openai"] and .outboundTag == "warp-ipv6") and
  any(.routing.rules[]; .inboundTag == ["AGX-Vm"] and .outboundTag == "socks-AGX-Vm" and (has("domain") | not)) and
  any(.routing.rules[]; .inboundTag == ["AGX-Tr"] and .network == "tcp,udp" and .outboundTag == "warp") and
  any(.outbounds[]; .tag == "socks-AGX-Vm" and .settings == {address:"127.0.0.1",port:50080,user:"user",pass:"pass"}) and
  any(.outbounds[]; .tag == "warp-ipv6" and .targetStrategy == "ForceIPv6" and .settings.port == 40000) and
  any(.outbounds[]; .tag == "warp" and .targetStrategy == "ForceIPv4" and .settings.port == 40000)
' "$XRAY_CONFIG" >/dev/null
if [[ -n "${AGX_TEST_OUTPUT_DIR:-}" ]]; then
  mkdir -p "$AGX_TEST_OUTPUT_DIR"
  cp "$XRAY_CONFIG" "$AGX_TEST_OUTPUT_DIR/node-warp.json"
fi
save_env
load_config_file "$ENV_FILE"
grep -Fq '|custom|private.test|openai|warp:ipv6' "$NODES_CONFIG"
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
    if [[ "${@: -1}" == https://6.ident.me/json && "${TEST_IDENT:-0}" == 1 ]]; then
      printf '{"ip":"2001:db8::46","cc":"DE","asn":64501,"aso":"Backup IPv6"}'
      return 0
    fi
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
  grep -Eq 'VPS IPv6 +公网 IP 查询失败 · 未确认出口' "$stage/ip-view"
  grep -Fq -- '--interface 2001:db8::2' "$geojs_log"
  PUBLIC_IPS_DETECTED=0 TEST_IPV4_ROUTED=0
  : >"$geojs_log"
  show_public_ips >"$stage/ip-view"
  grep -Eq 'VPS IPv4 +未检测到可用路由' "$stage/ip-view"
  if grep -q -- '^-4' "$geojs_log"; then exit 1; fi
  PUBLIC_IPS_DETECTED=0 TEST_IPV4_ROUTED=1 TEST_IPV4_REPLIES=0
  show_public_ips >"$stage/ip-view"
  grep -Eq 'VPS IPv4 +公网 IP 查询失败 · 未确认出口' "$stage/ip-view"
  grep -Fq -- '--interface 192.0.2.2' "$geojs_log"
  PUBLIC_IPS_DETECTED=0 TEST_IPV4_REPLIES=1 TEST_IDENT=1
  : >"$geojs_log"
  show_public_ips >"$stage/ip-view"
  [[ "$(public_ipv6_details)" == '2001:db8::46|DE|AS64501|Backup IPv6' ]]
  [[ "$(wc -l <"$geojs_log")" -eq 3 ]]
  grep -Eq '^-6fsS .*--interface 2001:db8::2 .*https://6\.ident\.me/json$' "$geojs_log"
)
(
  require_root() { :; }
  load_env() { :; }
  ensure_nodes_config() { :; }
  edit_node_warp() { printf 'ACTION_NODE'; }
  configure_warp() { printf 'ACTION_WARP'; }
  configure_node_egress() { printf 'ACTION_EGRESS'; }
  configure_client_fingerprint() { printf 'ACTION_FINGERPRINT'; }
  for action in '9:NODE' '10:WARP' '11:EGRESS' '12:FINGERPRINT'; do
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
sed -i '2s/|custom|.*$/|global|||/' "$NODES_CONFIG"
apply_runtime_config
jq -e '
  any(.routing.rules[]; .inboundTag == ["AGX-Vm"] and .domain == ["domain:example.com"] and .outboundTag == "warp") and
  all(.routing.rules[]; .outboundTag != "warp-ipv6")
' "$XRAY_CONFIG" >/dev/null
if [[ -n "${AGX_TEST_OUTPUT_DIR:-}" ]]; then
  cp "$XRAY_CONFIG" "$AGX_TEST_OUTPUT_DIR/node-warp-restored.json"
fi
# Disabled global menus reject changes before prompting.
for menu_option in {2..5}; do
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
tag=Test
select_node_warp >/dev/null <<<""
[[ "$node_policy" == 'global|||' ]]
select_node_warp >/dev/null <<<$'custom\n\n\n'
[[ "$node_policy" == 'custom|||warp:ipv4' ]]
select_node_warp warp:ipv4 >/dev/null <<<$'CuStOm\nextra.test\nopenai\nwarp-IPv6'
[[ "$node_policy" == 'custom|extra.test|openai|warp:ipv6' ]]
select_node_warp warp:ipv6 extra.test openai >/dev/null <<<$'custom\nALL\n'
[[ "$node_policy" == 'custom|all||warp:ipv6' ]]
select_node_warp warp:ipv6 all >/dev/null <<<$'custom\nNone\n\n'
[[ "$node_policy" == 'custom|||warp:ipv6' ]]
select_node_warp warp:ipv6 >/dev/null <<<Off
[[ "$node_policy" == 'off|||' ]]
select_node_warp >/dev/null <<<GLOBAL
[[ "$node_policy" == 'global|||' ]]
if (select_node_warp <<<invalid) >/dev/null 2>&1; then exit 1; fi
select_node_warp warp:ipv6 a.test,b.test google,openai custom >/dev/null <<<$'\n-A.test,+c.test,b.test\n-google,+github,openai\n'
[[ "$node_policy" == 'custom|b.test,c.test|openai,github|warp:ipv6' ]]
select_node_warp warp:ipv6 a.test google custom >/dev/null <<<Global
[[ "$node_policy" == 'global|||' ]]
select_node_warp '' '' '' off >/dev/null <<<''
[[ "$node_policy" == 'off|||' ]]
for invalid in '|custom|warp:ipv6|a.test|google' '' '|off||' '|global||||' '|custom|ipv4||' '|custom|||' '|off|warp:ipv4||' \
  '|global||bad.test|' '|custom|all|google|warp:ipv6' '|custom|x,,y||warp:ipv4' '|custom||../bad|warp:ipv4'; do
  (
    NODES_CONFIG="$stage/bad.nodes"
    printf 'Bad|vless|/bad|19999|direct%s\n' "$invalid" >"$NODES_CONFIG"
    if (validate_nodes_config >/dev/null 2>&1); then exit 1; fi
  )
done
brand 'WARP geosite' default 'Long-node-label-1234567890' >"$stage/long-title"
grep -Eq '^◆ .*Long-node-label-1234567890 WARP geosite +Enter · 默认 \| 0 · 退出$' "$stage/long-title"
(
  WARP_ENABLED=0 WARP_IP_FAMILY=ipv6
  apply_runtime_config() { printf 'APPLIED:%s:%s:%s\n' "$WARP_ENABLED" "$WARP_IP_FAMILY" "$2"; }
  (
    command() {
      [[ "${1:-}:${2:-}" != -v:warp-cli ]] || return 1
      builtin command "$@"
    }
    begin_config_change() { printf 'SNAPSHOT\n'; }
    if (configure_warp <<<$'1\n\n\n\n\nn') >"$stage/declined" 2>&1; then exit 1; fi
    if grep -Eq 'SNAPSHOT|APPLIED:' "$stage/declined"; then exit 1; fi
    configure_warp >"$stage/accepted" <<<$'1\n\n\n\n\ny'
    [[ "$(cat "$stage/accepted")" == *'确认安装 Cloudflare WARP 客户端?'*SNAPSHOT*APPLIED:* ]]
  )
  warp-cli() { return 0; }
  configure_warp >"$stage/warp-enable" <<'EOF'
1




EOF
  grep -Fq 'APPLIED:1:ipv6:auto' "$stage/warp-enable"
  WARP_ENABLED=0
  configure_warp >"$stage/warp-enable" <<'EOF'
1



warp-IPv6
EOF
  grep -Fq 'APPLIED:1:ipv6:auto' "$stage/warp-enable"
)

sed -i '2s/|global|||$/|custom|private.test||warp:ipv6/' "$NODES_CONFIG"
traffic_rename_tag() { :; }
edit_node_profile >/dev/null <<'EOF'
AGX-Vm
AGX-Edited





EOF
grep -Fq '|custom|private.test||warp:ipv6' "$NODES_CONFIG"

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
qrencode() { [[ "$3" == -o ]] && printf '<svg xmlns="http://www.w3.org/2000/svg"/>\n' >"$4"; }
generate_nodes
# A late renderer failure must not expose any candidate files.
(
  before="$(sha256sum "$NODES_FILE" "$SUBSCRIPTION_DIR"/*)"
  SERVER=changed.example.org
  write_subscription_panel() { return 1; }
  if generate_nodes; then exit 1; fi
  [[ "$(sha256sum "$NODES_FILE" "$SUBSCRIPTION_DIR"/*)" == "$before" ]]
  ! compgen -G "$SUBSCRIPTION_DIR/.build.*" >/dev/null
)
NGINX_CONFIG="$stage/argo-xray.conf"
nginx() { :; }
write_nginx_config
[[ "$(grep -Fc 'add_header Profile-Title "base64:QXJnby1YcmF5";' "$NGINX_CONFIG")" == 5 ]]
[[ "$(grep -Fc 'add_header Profile-Update-Interval 24;' "$NGINX_CONFIG")" == 5 ]]
grep -Fq '<title>AGX Subscription</title>' "$SUBSCRIPTION_DIR/index.html"
[[ "$(grep -o 'class="download file-qr"' "$SUBSCRIPTION_DIR/index.html" | wc -l)" == 5 ]]
grep -Fq "filename=\"$PROJECT_NAME.yaml\"" "$NGINX_CONFIG"
grep -Fq "filename=\"$PROJECT_NAME.json\"" "$NGINX_CONFIG"
grep -Fq '~*shadowrocket ' "$NGINX_CONFIG"
base64 -d "$SUBSCRIPTION_DIR/subscription.shadowrocket" >"$DATA_DIR/rocket.txt"
grep -Fq 'obfs=websocket' "$DATA_DIR/rocket.txt"
grep -Fq '"rule-set:ads": "rcode://success"' "$SUB_CLASH_FILE"
grep -Fq 'RULE-SET,cnip,DIRECT,no-resolve' "$SUB_CLASH_FILE"
grep -Fq 'https://1.1.1.1/dns-query#PROXY' "$SUB_CLASH_FILE"
jq -e '
  .dns.final == "remote" and .route.final == "PROXY" and
  any(.dns.servers[]; .type == "https" and .detour == "PROXY") and
  any(.dns.servers[]; .type == "fakeip") and
  [.route.rule_set[].tag] == ["ads","cn","cnip"] and
  all(.route.rules[]; .action != "resolve")
' "$SUB_SING_BOX_FILE" >/dev/null
base64 -d "$SUBSCRIPTION_DIR/subscription.throne" >"$DATA_DIR/throne.txt"
base64 -d "$SUBSCRIPTION_DIR/subscription.v2rayn" >"$DATA_DIR/v2.txt"
grep -Fq 'max_early_data=2560' "$DATA_DIR/throne.txt"
grep -Fq 'v2rayn://shadowsocks/' "$DATA_DIR/v2.txt"
for route in raw auto base64 clash sing-box; do
  grep -Fq "location = /${UUID}/$route-qr.svg {" "$NGINX_CONFIG"
  grep -Fq '<svg' "$SUBSCRIPTION_DIR/subscription.$route.svg"
done
[[ $(wc -l <"$NODES_FILE") == 5 ]]
jq empty "$SUB_SING_BOX_FILE"
grep -Fq 'mux%3D0' "$NODES_FILE"
grep -Fq 'plugin-opts: {mux: false,' "$SUB_CLASH_FILE"
grep -Fq 'mux=0;mode=websocket;' "$SUB_SING_BOX_FILE"
[[ $(UI_LANGUAGE=en ui_text '独立设置') == 'Custom' ]]
[[ $(UI_LANGUAGE=zh ui_text '独立设置') == '独立设置' && -z "$C_RESET" ]]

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
