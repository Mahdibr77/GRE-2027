#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
S="$ROOT/gre.sh"
fail(){ echo "FAIL: $*" >&2; exit 1; }
bash -n "$S" || fail "خطای نحو Bash"
grep -q 'set -Eeuo pipefail' "$S" || fail "حالت سخت‌گیرانه فعال نیست"
grep -q 'valid_ip' "$S" || fail "اعتبارسنجی IP وجود ندارد"
grep -q 'wan_for' "$S" || fail "تشخیص رابط خروجی وجود ندارد"
grep -q "'!' --dport" "$S" || fail "استثنای SSH از DNAT وجود ندارد"
grep -q 'iptables -w' "$S" || fail "انتظار قفل iptables فعال نیست"
grep -q 'ip tunnel add' "$S" || fail "ساخت تونل وجود ندارد"
grep -q 'ip tunnel del' "$S" || fail "حذف تونل وجود ندارد"
if grep -Eq 'iptables[^#]* -F([[:space:]]|$)' "$S"; then fail "پاک‌سازی عمومی فایروال ممنوع است"; fi
echo "PASS: آزمون‌های ایستای GRE 2027"
