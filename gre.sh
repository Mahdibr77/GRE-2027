#!/usr/bin/env bash
# GRE 2027 - سامانه مدیریت تونل GRE
set -Eeuo pipefail
IFS=$'\n\t'
APP="GRE 2027"
TUN="gre2027"
STATE_DIR="/etc/gre-2027"
STATE="$STATE_DIR/state"
SYSCTL="/etc/sysctl.d/99-gre-2027.conf"
IRAN_IP="10.200.0.2"
FOREIGN_IP="10.200.0.1"
NET="10.200.0.0/30"
MTU_DEFAULT=1476

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  R=$'\033[0m'; B=$'\033[1;34m'; G=$'\033[1;32m'; Y=$'\033[1;33m'; C=$'\033[1;36m'; E=$'\033[1;31m'
else R=""; B=""; G=""; Y=""; C=""; E=""; fi
info(){ printf '%s[اطلاعات]%s %s\n' "$C" "$R" "$*"; }
ok(){ printf '%s[موفق]%s %s\n' "$G" "$R" "$*"; }
warn(){ printf '%s[هشدار]%s %s\n' "$Y" "$R" "$*"; }
die(){ printf '%s[خطا]%s %s\n' "$E" "$R" "$*" >&2; exit 1; }
banner(){
  printf '%s\n' "$B"
  printf '╔════════════════════════════════════════════╗\n'
  printf '║                 GRE 2027                  ║\n'
  printf '║       مدیریت هوشمند تونل GRE              ║\n'
  printf '╚════════════════════════════════════════════╝\n'
  printf '%s\n' "$R"
}
root(){ [[ "$EUID" -eq 0 ]] || die "با دسترسی root اجرا کنید: sudo bash gre.sh"; }
cmd(){ command -v "$1" >/dev/null 2>&1 || die "ابزار موردنیاز موجود نیست: $1"; }
valid_ip(){
  python3 -c 'import ipaddress,sys; ipaddress.IPv4Address(sys.argv[1])' "$1" >/dev/null 2>&1
}
ask(){
  local label="$1" default="${2:-}" answer
  if [[ -n "$default" ]]; then read -r -p "$label [$default]: " answer; printf '%s' "${answer:-$default}"
  else read -r -p "$label: " answer; printf '%s' "$answer"; fi
}
wan_for(){
  ip -4 route get "$1" 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}'
}
rule(){
  local table="$1"; shift
  iptables -w -t "$table" -C "$@" >/dev/null 2>&1 || iptables -w -t "$table" -I "$@"
}
unrule(){
  local table="$1"; shift
  while iptables -w -t "$table" -C "$@" >/dev/null 2>&1; do iptables -w -t "$table" -D "$@" || break; done
}
save_state(){
  install -d -m 700 "$STATE_DIR"
  umask 077
  printf "ROLE='%s'\nLOCAL_PUBLIC_IP='%s'\nREMOTE_PUBLIC_IP='%s'\nWAN_IF='%s'\nLOCAL_TUN_IP='%s'\nREMOTE_TUN_IP='%s'\nSSH_PORT='%s'\nMTU='%s'\n" "$ROLE" "$LOCAL_PUBLIC_IP" "$REMOTE_PUBLIC_IP" "$WAN_IF" "$LOCAL_TUN_IP" "$REMOTE_TUN_IP" "$SSH_PORT" "$MTU" > "$STATE"
  chmod 600 "$STATE"
}
load_state(){
  [[ -f "$STATE" ]] || die "فایل تنظیمات پیدا نشد؛ ابتدا نصب را اجرا کنید."
  [[ "$(stat -c '%a' "$STATE")" == "600" ]] || die "مجوز فایل تنظیمات باید 600 باشد."
  # فایل فقط توسط همین اسکریپت و با دسترسی root ساخته می‌شود.
  source "$STATE"
}
install_sysctl(){
  printf '# GRE 2027\nnet.ipv4.ip_forward = 1\n' > "$SYSCTL"
  chmod 644 "$SYSCTL"
  sysctl --system >/dev/null
}
setup_tunnel(){
  if ip link show dev "$TUN" >/dev/null 2>&1; then
    ip tunnel change "$TUN" mode gre local "$LOCAL_PUBLIC_IP" remote "$REMOTE_PUBLIC_IP" ttl 255
  else
    ip tunnel add "$TUN" mode gre local "$LOCAL_PUBLIC_IP" remote "$REMOTE_PUBLIC_IP" ttl 255
  fi
  ip link set dev "$TUN" mtu "$MTU" up
  ip addr replace "$LOCAL_TUN_IP/30" dev "$TUN"
}
setup_common(){
  # پروتکل GRE شماره 47 است؛ این قانون فقط GRE از همتای مشخص را می‌پذیرد.
  rule filter INPUT -i "$WAN_IF" -s "$REMOTE_PUBLIC_IP" -p 47 -j ACCEPT
  install_sysctl
}
setup_iran(){
  setup_common
  # پورت SSH محلی از DNAT مستثناست؛ هیچ قانون عمومی برای انتقال SSH ساخته نمی‌شود.
  rule nat PREROUTING -i "$WAN_IF" -p tcp '!' --dport "$SSH_PORT" -j DNAT --to-destination "$REMOTE_TUN_IP"
  rule nat PREROUTING -i "$WAN_IF" -p udp -j DNAT --to-destination "$REMOTE_TUN_IP"
  rule nat POSTROUTING -o "$TUN" -d "$REMOTE_TUN_IP" -j MASQUERADE
  rule filter FORWARD -i "$WAN_IF" -o "$TUN" -d "$REMOTE_TUN_IP" -j ACCEPT
  rule filter FORWARD -i "$TUN" -o "$WAN_IF" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
}
setup_foreign(){
  setup_common
  rule filter FORWARD -i "$TUN" -o "$WAN_IF" -s "$REMOTE_TUN_IP" -j ACCEPT
  rule filter FORWARD -i "$WAN_IF" -o "$TUN" -d "$REMOTE_TUN_IP" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
  rule nat POSTROUTING -s "$NET" -o "$WAN_IF" -j MASQUERADE
}
install(){
  root
  for c in ip iptables sysctl python3 awk stat; do cmd "$c"; done
  banner
  printf '1) سرور ایران\n2) سرور خارج\n'
  ROLE="$(ask 'نقش این سرور را انتخاب کنید' '1')"
  [[ "$ROLE" == 1 || "$ROLE" == 2 ]] || die "انتخاب نامعتبر است."
  LOCAL_PUBLIC_IP="$(ask 'IP عمومی همین سرور')"
  REMOTE_PUBLIC_IP="$(ask 'IP عمومی سرور مقابل')"
  valid_ip "$LOCAL_PUBLIC_IP" || die "IP محلی معتبر نیست."
  valid_ip "$REMOTE_PUBLIC_IP" || die "IP سرور مقابل معتبر نیست."
  [[ "$LOCAL_PUBLIC_IP" != "$REMOTE_PUBLIC_IP" ]] || die "IP دو سرور نباید یکسان باشد."
  WAN_IF="$(wan_for "$REMOTE_PUBLIC_IP")"
  [[ -n "$WAN_IF" ]] || die "رابط شبکه خروجی قابل تشخیص نیست."
  MTU="$(ask 'MTU تونل' "$MTU_DEFAULT")"
  [[ "$MTU" =~ ^[0-9]+$ ]] && (( MTU >= 576 && MTU <= 9000 )) || die "MTU باید بین 576 و 9000 باشد."
  if [[ "$ROLE" == 1 ]]; then
    LOCAL_TUN_IP="$IRAN_IP"; REMOTE_TUN_IP="$FOREIGN_IP"
    SSH_PORT="$(ask 'پورت SSH سرور ایران (مستثنا از تونل)' '22')"
    [[ "$SSH_PORT" =~ ^[0-9]+$ ]] && (( SSH_PORT > 0 && SSH_PORT < 65536 )) || die "پورت SSH نامعتبر است."
  else
    LOCAL_TUN_IP="$FOREIGN_IP"; REMOTE_TUN_IP="$IRAN_IP"; SSH_PORT="22"
  fi
  info "رابط اینترنت: $WAN_IF | رابط GRE: $TUN | آدرس تونل: $LOCAL_TUN_IP/30"
  warn "مسیر پیش‌فرض تغییر نمی‌کند و هیچ قانون موجودی پاک نمی‌شود."
  read -r -p "برای اعمال تنظیمات عبارت YES را وارد کنید: " confirm
  [[ "$confirm" == YES ]] || die "عملیات لغو شد."
  setup_tunnel
  if [[ "$ROLE" == 1 ]]; then setup_iran; else setup_foreign; fi
  save_state
  ok "پیکربندی GRE انجام شد."
  info "روی سرور ایران، TCP پورت $SSH_PORT از DNAT مستثنا است."
  warn "پروتکل GRE شماره IP 47 است، نه پورت TCP/UDP 47؛ فایروال دیتاسنتر را نیز بررسی کنید."
}
status(){
  root; banner
  if ip link show "$TUN" >/dev/null 2>&1; then
    ip -details link show "$TUN"; ip -4 addr show dev "$TUN"; ip -s link show "$TUN"
  else warn "رابط $TUN وجود ندارد."; fi
  if [[ -f "$STATE" ]]; then load_state; info "نقش: $ROLE | رابط اینترنت: $WAN_IF"; fi
}
remove(){
  root; cmd ip; cmd iptables; load_state
  warn "فقط قوانین ثبت‌شده GRE 2027 حذف می‌شوند."
  read -r -p "برای تأیید عبارت DELETE را وارد کنید: " confirm
  [[ "$confirm" == DELETE ]] || die "حذف لغو شد."
  unrule filter INPUT -i "$WAN_IF" -s "$REMOTE_PUBLIC_IP" -p 47 -j ACCEPT
  if [[ "$ROLE" == 1 ]]; then
    unrule nat PREROUTING -i "$WAN_IF" -p tcp '!' --dport "$SSH_PORT" -j DNAT --to-destination "$REMOTE_TUN_IP"
    unrule nat PREROUTING -i "$WAN_IF" -p udp -j DNAT --to-destination "$REMOTE_TUN_IP"
    unrule nat POSTROUTING -o "$TUN" -d "$REMOTE_TUN_IP" -j MASQUERADE
    unrule filter FORWARD -i "$WAN_IF" -o "$TUN" -d "$REMOTE_TUN_IP" -j ACCEPT
    unrule filter FORWARD -i "$TUN" -o "$WAN_IF" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
  else
    unrule filter FORWARD -i "$TUN" -o "$WAN_IF" -s "$REMOTE_TUN_IP" -j ACCEPT
    unrule filter FORWARD -i "$WAN_IF" -o "$TUN" -d "$REMOTE_TUN_IP" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    unrule nat POSTROUTING -s "$NET" -o "$WAN_IF" -j MASQUERADE
  fi
  ip tunnel del "$TUN" 2>/dev/null || true
  rm -f "$STATE" "$SYSCTL"
  rmdir "$STATE_DIR" 2>/dev/null || true
  warn "فایل sysctl پروژه حذف شد؛ اگر forwarding قبلاً فعال بوده، مقدار قبلی را بازیابی کنید."
  ok "تنظیمات GRE 2027 حذف شد."
}
main(){
  case "${1:-}" in
    --install) install ;;
    --status) status ;;
    --remove) remove ;;
    --help|-h) banner; printf 'کاربرد: sudo bash gre.sh [--install|--status|--remove|--help]\n' ;;
    "") banner; printf '1) نصب / پیکربندی\n2) نمایش وضعیت\n3) حذف\n'; read -r -p 'انتخاب: ' choice
       case "$choice" in 1) install ;; 2) status ;; 3) remove ;; *) die "انتخاب نامعتبر است." ;; esac ;;
    *) die "گزینه ناشناخته؛ برای راهنما --help را اجرا کنید." ;;
  esac
}
trap 'rc=$?; if (( rc != 0 )); then printf "[خطا] عملیات با کد %s متوقف شد.\n" "$rc" >&2; fi' EXIT
main "$@"
