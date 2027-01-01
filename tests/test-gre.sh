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
grep -q 'FORWARD -i "$TUN" -o "$WAN_IF" -s "$REMOTE_TUN_IP"' "$S" || fail "مبدأ فوروارد سرور خارج باید IP تونل سرور ایران باشد"
grep -q 'FORWARD -i "$WAN_IF" -o "$TUN" -d "$REMOTE_TUN_IP"' "$S" || fail "مقصد مسیر برگشت باید IP تونل سرور ایران باشد"
grep -q 'iptables -w -t "$table" -I "$@"' "$S" || fail "قوانین باید در ابتدای زنجیره درج شوند"
echo "PASS: آزمون‌های ایستای GRE 2027"
