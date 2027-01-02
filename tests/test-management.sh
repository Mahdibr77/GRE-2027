#!/usr/bin/env bash
# Use a fake filesystem, network, curl and systemd. The host is not modified.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
export ROOT T
mkdir -p "$T/config"
cat > "$T/config/state" <<'STATE'
ROLE='2'
LOCAL_PUBLIC_IP='192.0.2.10'
REMOTE_PUBLIC_IP='198.51.100.20'
WAN_IF='eth0'
LOCAL_TUN_IP='10.200.0.1'
REMOTE_TUN_IP='10.200.0.2'
SSH_PORT=''
TCP_PORTS='443'
UDP_PORTS=''
MTU='1400'
ORIG_FORWARD='0'
STATE
touch "$T/config/rules" "$T/unit"
cat > "$T/bin" <<'OLD'
#!/usr/bin/env bash
printf 'legacy version\n'
OLD
chmod 755 "$T/bin"
cp "$T/bin" "$T/original"
cp "$T/config/state" "$T/state-before"
cp "$T/config/rules" "$T/rules-before"
cat > "$T/runner" <<'RUN'
#!/usr/bin/env bash
set -Eeuo pipefail
source "$ROOT/gre.sh"
DIR=$T/config; STATE=$DIR/state; RULES=$DIR/rules
SYSCTL_FILE=$T/sysctl; UNIT=$T/unit; BIN=$T/bin; LOCK=$T/lock
root(){ :; }
need(){ if [[ $1 == curl && ${NO_CURL:-0} == 1 ]]; then die "curl missing"; fi; }
load_state(){ source "$STATE"; }
wan_for(){ if [[ $1 == "$REMOTE_TUN_IP" ]]; then echo "$TUN"; else echo eth0; fi; }
has_ipv4(){ :; }
has_tunnel_address(){ :; }
tunnel_route_free(){ :; }
ss(){ :; }
sshd(){ :; }
ip(){
  local IFS=' '
  case "$*" in
    'tunnel show gre2027') echo "gre2027: gre/ip remote $REMOTE_PUBLIC_IP local $LOCAL_PUBLIC_IP ttl 255";;
    'link show dev gre2027'|'-s link show dev gre2027') return 0;;
    '-j link show dev gre2027') if [[ ${BAD_MTU:-0} == 0 ]]; then echo '[{"flags":["UP"],"mtu":1400}]'; else echo '[{"flags":["UP"],"mtu":1300}]'; fi;;
    *) echo "unexpected ip change: $*" >> "$T/mutations"; return 1;;
  esac
}
iptables(){
  local IFS=' '
  case "$*" in
    *' -C '*) [[ ${MISSING_RULE:-0} == 0 ]];;
    *) echo "unexpected firewall change: $*" >> "$T/mutations"; return 1;;
  esac
}
systemctl(){
  case "$1" in
    is-active|is-enabled) [[ ${INACTIVE:-0} == 0 ]];;
    enable|restart) echo "$1" >> "$T/mutations";;
    *) return 1;;
  esac
}
sysctl(){ echo 1; }
ping(){
  if [[ ${NO_PING:-0} != 0 ]]; then
    echo '5 packets transmitted, 0 received, 100% packet loss, time 4010ms'
    return 1
  elif [[ ${PARTIAL_PING:-0} == 1 ]]; then
    echo '5 packets transmitted, 3 received, 40% packet loss, time 4010ms'
  else
    echo '5 packets transmitted, 5 received, 0% packet loss, time 4010ms'
  fi
}
python3(){
  if [[ $2 == *'socket.SO_BINDTODEVICE'* ]]; then
    [[ $3 == "${EXPECT_TARGET:-10.200.0.1}" && $4 == 443 && $5 == "${EXPECT_DEV:-}" && ${NO_TCP:-0} == 0 ]]
  else command python3 "$@"; fi
}
mv(){
  if [[ ${BAD_SWAP:-0} == 1 && ${@: -1} == "$BIN" ]]; then return 1; fi
  command mv "$@"
}
curl(){
  [[ ${BAD_DOWNLOAD:-0} == 0 ]] || return 1
  local last="${@: -1}"
  cp "$ROOT/gre.sh" "$last"
  if [[ ${MARKER:-0} == 1 ]]; then sed -i '2i touch "$T/executed"' "$last"; fi
}
case "$1" in
  update) update_config "$ROOT/gre.sh";;
  self-update) update_config "$BIN";;
  rollback) rollback_config;;
  check) check_config;;
  status) status;;
  repair) repair_config;;
esac
RUN
chmod +x "$T/runner"
run(){ bash "$T/runner" "$@"; }
printf 'NO\n' | MARKER=1 run self-update > "$T/out" 2>&1
[[ ! -e $T/executed ]]
# Cancel leaves the old binary, configuration and network untouched.
printf 'NO\n' | run update > "$T/out" 2>&1
cmp "$T/bin" "$T/original"; [[ ! -e $T/config/previous.sh ]]
printf 'UPDATE\n' | NO_CURL=1 run update > "$T/out" 2>&1
cmp "$T/bin" "$ROOT/gre.sh"; cmp "$T/config/previous.sh" "$T/original"
cmp "$T/config/state" "$T/state-before"; cmp "$T/config/rules" "$T/rules-before"
[[ ! -e $T/mutations ]]
# A no-op update must retain the previous backup.
printf 'UPDATE\n' | run update > "$T/out" 2>&1
cmp "$T/config/previous.sh" "$T/original"
printf 'ROLLBACK\n' | run rollback > "$T/out" 2>&1
cmp "$T/bin" "$T/original"; cmp "$T/config/previous.sh" "$ROOT/gre.sh"
if printf 'UPDATE\n' | BAD_SWAP=1 run update > "$T/out" 2>&1; then exit 1; fi
cmp "$T/bin" "$T/original"; cmp "$T/config/previous.sh" "$ROOT/gre.sh"
# Failed download leaves old version fully intact.
if BAD_DOWNLOAD=1 run self-update > "$T/out" 2>&1; then exit 1; fi
cmp "$T/bin" "$T/original"; cmp "$T/config/state" "$T/state-before"
printf 'UPDATE\n' | run self-update > "$T/out" 2>&1
cmp "$T/bin" "$ROOT/gre.sh"; [[ ! -e $T/mutations ]]
# Read-only status reports successful, degraded and unconfirmed peer tests.
run status > "$T/out" 2>&1
grep -Fq 'CONNECTED (0% packet loss)' "$T/out"
rc=0; PARTIAL_PING=1 run status > "$T/out" 2>&1 || rc=$?
[[ $rc == 2 ]]; grep -Fq 'DEGRADED (40% packet loss)' "$T/out"
rc=0; NO_PING=1 run status > "$T/out" 2>&1 || rc=$?
[[ $rc == 2 ]]; grep -Fq 'NOT CONFIRMED' "$T/out"
rc=0; BAD_MTU=1 run status > "$T/out" 2>&1 || rc=$?
[[ $rc == 1 ]]; grep -Fq 'DOWN / CONFIG MISMATCH' "$T/out"
[[ ! -e $T/mutations ]]
# Diagnostic success, ambiguous ICMP and real local/rule/TCP failures.
run check > "$T/out" 2>&1
grep -Fq 'check-haye mojood movafagh' "$T/out"
grep -Fq 'service local' "$T/out"
sed -i "s/ROLE='2'/ROLE='1'/;s/LOCAL_TUN_IP=.*/LOCAL_TUN_IP='10.200.0.2'/;s/REMOTE_TUN_IP=.*/REMOTE_TUN_IP='10.200.0.1'/;s/SSH_PORT=.*/SSH_PORT='22'/" "$T/config/state"
EXPECT_DEV=gre2027 run check > "$T/out" 2>&1
grep -Fq 'peer az tarighe gre2027' "$T/out"
cp "$T/state-before" "$T/config/state"
rc=0; NO_PING=1 run check > "$T/out" 2>&1 || rc=$?
[[ $rc == 2 ]]
rc=0; MISSING_RULE=1 run check > "$T/out" 2>&1 || rc=$?
[[ $rc == 1 ]]; grep -Fq 'Rule missing' "$T/out"
rc=0; NO_TCP=1 run check > "$T/out" 2>&1 || rc=$?
[[ $rc == 1 ]]; grep -Fq 'service not reachable' "$T/out"
rc=0; INACTIVE=1 run check > "$T/out" 2>&1 || rc=$?
[[ $rc == 1 ]]
rc=0; BAD_MTU=1 run check > "$T/out" 2>&1 || rc=$?
[[ $rc == 1 ]]; grep -Fq "MTU namotabar" "$T/out"
[[ ! -e $T/mutations ]]
printf 'NO\n' | run repair > "$T/out" 2>&1
[[ ! -e $T/mutations ]]
printf 'REPAIR\n' | run repair > "$T/out" 2>&1
grep -Fxq restart "$T/mutations"
cmp "$T/config/state" "$T/state-before"; cmp "$T/config/rules" "$T/rules-before"
echo 'PASS: update/no-op/rollback/download failure preserve live network; health check and explicit repair'
