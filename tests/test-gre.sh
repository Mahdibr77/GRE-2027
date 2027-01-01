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
grep -q 'contains_port "$TCP_PORTS" "$port"' "$S" || fail 'SSH exclusion validation missing'
grep -q 'iptables -w -t "$table" -C' "$S" || fail 'idempotent rule check missing'
grep -q 'iptables -w -t "$table" -D' "$S" || fail 'targeted rule deletion missing'
grep -q 'REMOTE_PUBLIC_IP" -d "$LOCAL_PUBLIC_IP" -p 47' "$S" || fail 'GRE peer restriction missing'
grep -q 'systemctl enable --now gre-2027.service' "$S" || fail 'boot persistence missing'
grep -q 'ORIG_FORWARD' "$S" || fail 'previous forwarding state not saved'
if grep -Eq 'iptables[^#]* -F([[:space:]]|$)' "$S"; then fail 'firewall flush command found'; fi
if grep -Eq 'ip route (add|replace|del)|ip rule (add|del)' "$S"; then fail 'route mutation found'; fi
if grep -Eq 'DNAT.*--dport 22|--dport.*22.*DNAT' "$S"; then fail 'SSH DNAT found'; fi
pass 'SSH isolation, limited DNAT, firewall ownership and persistence'

if LC_ALL=C grep -n '[^ -~]' "$S"; then fail 'non-ASCII text found in terminal script'; fi
grep -q "step 'Entekhab-e noe server'" "$S" || fail 'guided installer steps missing'
grep -q 'KHOLASE NASB' "$S" || fail 'installation summary missing'
grep -q 'Server Kharej' "$S" || fail 'Finglish role label missing'
pass 'Finglish-only terminal UI and guided installation'


# Arithmetic and input regression tests.
[[ $(normalize_ports 00022,00443) == 22,443 ]] || fail 'port canonicalization'
contains_port "$(normalize_ports 00022,443)" "$(decimal 00022 1 65535)" || fail 'zero-padded SSH bypass'
for bad in 9999999999999999999999999 80,080 22,22 00000 65536 80,; do
  if valid_ports "$bad"; then fail "invalid port accepted: $bad"; fi
done
[[ $(decimal 00800 576 9000) == 800 ]] || fail 'zero-padded MTU'
if decimal 9999999999999999 576 9000; then fail 'overflow accepted'; fi
pass 'canonical numeric inputs, duplicate rejection and overflow protection'

# Exercise the actual route overlap parser using mocked ip output only.
(
  ip(){ printf '%s\n' '[{"dst":"default"},{"dst":"192.0.2.0/24"}]'; }
  tunnel_route_free
  ip(){ printf '%s\n' '[{"dst":"10.0.0.0/8"}]'; }
  if tunnel_route_free; then fail 'overlapping route accepted'; fi
  ip(){ printf '%s\n' '[{"dst":"10.200.0.2"}]'; }
  if tunnel_route_free; then fail 'overlapping host route accepted'; fi
)
pass 'route overlap parser'
# README commands and preview must stay synchronized.
python3 - "$ROOT" <<'PY_DOC'
from pathlib import Path
import re,sys
root=Path(sys.argv[1])
a=(root/'README.md').read_text()
b=(root/'README.en.md').read_text()
for s in (a,b):
    assert s.count('<div ')==s.count('</div>')
    for op in ('install','update','remove'):
        assert sum(line.endswith(f'--{op}\'') and line.startswith('sudo bash -c ') for line in s.splitlines())==1
assert re.findall(r'```(?:bash|text)\n.*?\n```',a,re.S)==re.findall(r'```(?:bash|text)\n.*?\n```',b,re.S)
print('PASS: both README command sets match')
PY_DOC

# Assert output visually and behaviorally using an isolated mock host.
bash "$ROOT/tests/test-installer.sh"
bash "$ROOT/tests/test-management.sh"

printf "All GRE 2027 tests passed.\n"
