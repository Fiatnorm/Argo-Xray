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
[[ "$SERVER:$SERVER_PORT:$ORIGIN_PORT:$WARP_PROXY_PORT" == www.wto.org:443:8080:40000 ]]
UUID=11111111-1111-4111-8111-111111111111 ARGO_DOMAIN=tunnel.example.com ARGO_TOKEN=test-token
WARP_ENABLED=1 WARP_DOMAINS=example.com WARP_IP_FAMILY=ipv4
UI_LANGUAGE=zh
prompt_install_values >"$stage/first-install" <<'EOF'





EOF
grep -Fq 'Argo 回源端口 [8080]' "$stage/first-install"
ensure_nodes_config
mkdir -p "$stage/argo-xray-nodes-backup" "$stage/argofusion-nodes-backup"
cp "$NODES_CONFIG" "$stage/argo-xray-nodes-backup/nodes.conf"
cp "$NODES_CONFIG" "$stage/argofusion-nodes-backup/nodes.conf"
tar -C "$stage" -czf "$stage/current.tar.gz" argo-xray-nodes-backup
tar -C "$stage" -czf "$stage/foreign.tar.gz" argofusion-nodes-backup
validate_backup_archive "$stage/current.tar.gz"
if (validate_backup_archive "$stage/foreign.tar.gz" >/dev/null 2>&1); then exit 1; fi
prompt_install_values >"$stage/reinstall" <<'EOF'




9080
EOF
grep -Fq 'Argo 回源端口 [8080]' "$stage/reinstall"
[[ "$ORIGIN_PORT" == 9080 ]]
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
begin_config_change() { :; }
apply_runtime_config() { write_xray_config "$XRAY_CONFIG" "${XRAY_TEST_BINARY:-}"; }
detect_public_ips() { :; }
configure_node_warp >/dev/null <<'EOF'
AGX-Vm
2
EOF
jq -e '
  any(.routing.rules[]; .inboundTag == ["AGX-Vm"] and .domain == ["domain:example.com"] and .outboundTag == "warp") and
  all(.routing.rules[]; .outboundTag != "warp-ipv6")
' "$XRAY_CONFIG" >/dev/null
if [[ -n "${AGX_TEST_OUTPUT_DIR:-}" ]]; then
  cp "$XRAY_CONFIG" "$AGX_TEST_OUTPUT_DIR/node-warp-restored.json"
fi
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
write_subscription_panel() { :; }
qrencode() { printf '<svg/>\n' >"$SUB_AUTO_QR_FILE"; }
generate_nodes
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
