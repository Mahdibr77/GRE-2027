#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
S="$ROOT/gre.sh"
fail(){ printf 'FAIL: %s\n' "$*" >&2; exit 1; }
pass(){ printf 'PASS: %s\n' "$*"; }

bash -n "$S" || fail 'Bash syntax'
source "$S"

valid_ip 192.0.2.1 || fail 'valid IPv4 rejected'
if valid_ip 999.1.1.1; then fail 'invalid IPv4 accepted'; fi
valid_ports '' || fail 'empty port list rejected'
valid_ports 443,26983,57195 || fail 'valid TCP port list rejected'
valid_ports 00080,0081 || fail 'zero-padded port list rejected'
if valid_ports 0; then fail 'port zero accepted'; fi
if valid_ports 65536; then fail 'out-of-range port accepted'; fi
if valid_ports '22,abc'; then fail 'non-numeric port accepted'; fi
if valid_ports '1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16'; then fail 'more than 15 ports accepted'; fi
contains_port 22,443 22 || fail 'SSH port not detected'
if contains_port 443,26983 22; then fail 'unlisted SSH port falsely detected'; fi
pass 'IPv4 and port-list validation'

grep -q 'set -Eeuo pipefail' "$S" || fail 'strict mode missing'
grep -q 'multiport --dports' "$S" || fail 'port-scoped forwarding missing'
awk '/add_rule nat PREROUTING/ && /-j DNAT/ && !/multiport --dports/ { bad=1 } END { exit bad }' "$S" || fail 'unscoped DNAT found'
grep -q 'contains_port "$TCP_PORTS" "$SSH_PORT"' "$S" || fail 'SSH exclusion validation missing'
grep -q 'iptables -w -t "$table" -C' "$S" || fail 'idempotent rule check missing'
grep -q 'iptables -w -t "$table" -D' "$S" || fail 'targeted rule deletion missing'
grep -q 'REMOTE_PUBLIC_IP" -d "$LOCAL_PUBLIC_IP" -p 47' "$S" || fail 'GRE peer restriction missing'
grep -q 'systemctl enable gre-2027.service' "$S" || fail 'boot persistence missing'
grep -q 'ORIG_FORWARD' "$S" || fail 'previous forwarding state not saved'
if grep -Eq 'iptables[^#]* -F([[:space:]]|$)' "$S"; then fail 'firewall flush command found'; fi
if grep -Eq 'ip route (add|replace|del)|ip rule (add|del)' "$S"; then fail 'route mutation found'; fi
if grep -Eq 'DNAT.*--dport 22|--dport.*22.*DNAT' "$S"; then fail 'SSH DNAT found'; fi
pass 'SSH isolation, limited DNAT, firewall ownership and persistence'

if LC_ALL=C grep -n '[^ -~]' "$S"; then fail 'non-ASCII text found in terminal script'; fi
grep -q "step 'Entekhab-e noe server'" "$S" || fail 'guided installer steps missing'
grep -q 'INSTALL SUMMARY' "$S" || fail 'installation summary missing'
grep -q 'Server Kharaj' "$S" || fail 'Finglish role label missing'
pass 'Finglish-only terminal UI and guided installation'

printf 'All GRE 2027 tests passed.\n'
