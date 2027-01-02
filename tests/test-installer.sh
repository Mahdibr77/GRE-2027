#!/usr/bin/env bash
# Integration-style tests simulate host mutations; never touch real networking.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
export ROOT T
cat > "$T/runner" <<'RUN'
#!/usr/bin/env bash
set -Eeuo pipefail
source "$ROOT/gre.sh"
DIR=$T/config; STATE=$DIR/state; RULES=$DIR/rules
SYSCTL_FILE=$T/sysctl; UNIT=$T/unit; BIN=$T/bin; LOCK=$T/lock
root(){ :; }
need(){ :; }
peer_probe(){ return 2; }
wan_for(){ echo eth0; }
has_ipv4(){ [[ ${MISSING_IP:-0} != 1 ]]; }
tunnel_route_free(){ [[ ${ROUTE_CONFLICT:-0} != 1 ]]; }
sshd(){ :; }
ss(){ :; }
ip(){
  local IFS=" "
  case "$*" in
    *'link show'*) [[ -f $T/tunnel ]];;
    'tunnel show gre2027') echo "gre2027: ${MODE:-gre/ip} remote $REMOTE_PUBLIC_IP local ${ADDR:-$LOCAL_PUBLIC_IP} ttl 255";;
    *'tunnel del'*) rm -f "$T/tunnel";;
    *) return 0;;
  esac
}
sysctl(){ if [[ $1 == -n ]]; then echo 0; else echo "$*" >> "$T/changes"; fi; }
iptables(){
  local args; local IFS=' '; args="$*"
  case "$args" in
    *' -C '*) grep -Fxq -- "${args/ -C / -I }" "$T/firewall";;
    *' -I '*) echo "$args" >> "$T/firewall";;
    *' -D '*) grep -Fxv -- "${args/ -D / -I }" "$T/firewall" > "$T/tmp" || true; mv "$T/tmp" "$T/firewall";;
  esac
}
systemctl(){
  local IFS=" "
  printf '%s\n' "$*" >> "$T/changes"
  case "$1" in
    enable) touch "$T/tunnel"; [[ ${FAIL_START:-0} != 1 ]] || return 1;;
    is-active) [[ -f $T/tunnel ]];;
  esac
}
# Override the root-only state loader for test environments running unprivileged.
load_state(){ source "$STATE"; }
case "${1:-install}" in
  install) install_config;;
  remove) remove_config;;
  rules)
    mkdir -p "$DIR"; touch "$RULES" "$T/firewall"
    add_rule filter INPUT -p tcp --dport 443 -j ACCEPT
    add_rule filter INPUT -p tcp --dport 443 -j ACCEPT
    [[ $(wc -l < "$RULES") == 1 ]]
    [[ $(wc -l < "$T/firewall") == 1 ]]
    remove_rules
    [[ ! -s $T/firewall ]];;
esac
RUN
chmod +x "$T/runner"
run(){ bash "$T/runner" "$@"; }
assert(){ grep -Fq -- "$1" "$2" || { echo "Missing: $1" >&2; cat "$2"; exit 1; }; }
reset_test(){ rm -rf "$T/config" "$T/sysctl" "$T/unit" "$T/bin" "$T/tunnel" "$T/changes"; }
# Both roles see the intended addresses; a declined install writes no config.
printf '1\n192.0.2.10\n198.51.100.20\n\n443\n\nNO\n' | run > "$T/out" 2>&1
assert '1: Server Kharej' "$T/out"; assert '2: Server Iran' "$T/out"
assert 'Server Kharej entekhab shod' "$T/out"; assert '10.200.0.1/30' "$T/out"; assert 'MARHALE 07/07' "$T/out"
[[ ! -e $T/config && ! -e $T/changes ]]
printf '2\n198.51.100.20\n192.0.2.10\n\n443\n\n22\nNO\n' | run > "$T/out" 2>&1
assert 'Server Iran entekhab shod' "$T/out"; assert '10.200.0.2/30' "$T/out"
[[ ! -e $T/config ]]
printf '0\n' | run > "$T/out" 2>&1
[[ ! -e $T/config ]]
if printf '2\n198.51.100.20\n192.0.2.10\n\n00022,443\n\n22\n' | run > "$T/out" 2>&1; then exit 1; fi
assert 'Port-e SSH (22)' "$T/out"; [[ ! -e $T/config ]]
if printf '1\n192.0.2.10\n' | run > "$T/out" 2>&1; then exit 1; fi
assert 'Voroodi ghat shod' "$T/out"; [[ ! -e $T/config ]]
# Preflight refuses unusable public IP or overlapping tunnel route.
if printf '1\n192.0.2.10\n198.51.100.20\n' | MISSING_IP=1 run > "$T/out" 2>&1; then exit 1; fi
assert 'IP public-e local rooye WAN vojood nadarad' "$T/out"; [[ ! -e $T/config ]]
if printf '1\n192.0.2.10\n198.51.100.20\n' | ROUTE_CONFLICT=1 run > "$T/out" 2>&1; then exit 1; fi
assert 'Subnet-e 10.200.0.0/30' "$T/out"; [[ ! -e $T/config ]]
# Successful start (simulated), then remove.
printf '1\n192.0.2.10\n198.51.100.20\n\n00443\n\nYES\n' | run > "$T/out" 2>&1
assert 'NASB BA MOVAFAGHIAT TAMAM SHOD' "$T/out"; assert "ROLE='2'" "$T/config/state"; assert "TCP_PORTS='443'" "$T/config/state"
assert 'enable' "$T/changes"
cp "$T/changes" "$T/before"
if printf 'DELETE\n' | MODE=ipip/ip run remove > "$T/out" 2>&1; then exit 1; fi
if printf 'DELETE\n' | ADDR=192.0.2.100 run remove > "$T/out" 2>&1; then exit 1; fi
cmp "$T/before" "$T/changes"
[[ -f $T/tunnel && -f $T/config/state ]]
printf 'DELETE\n' | run remove > "$T/out" 2>&1
[[ ! -e $T/config && ! -e $T/tunnel && ! -e $T/unit ]]
reset_test
# A systemctl start error must roll back the partial install.
if printf '2\n198.51.100.20\n192.0.2.10\n\n443\n\n22\nYES\n' | FAIL_START=1 run > "$T/out" 2>&1; then exit 1; fi
assert 'bazgardani shod' "$T/out"
[[ ! -e $T/config && ! -e $T/tunnel && ! -e $T/unit && ! -e $T/bin ]]
reset_test
run rules
echo 'PASS: simulated roles, decline, EOF, SSH conflict, install, removal, rollback and rule idempotence'
