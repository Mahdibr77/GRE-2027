#!/usr/bin/env bash
# GRE 2027 - SSH-safe, port-scoped GRE manager
set -Eeuo pipefail
IFS=$'\n\t'

APP=GRE-2027
VERSION=2027.01.02.3
DOWNLOAD_URL=https://github.com/Mahdibr77/GRE-2027/releases/latest/download/gre.sh
# ROLE values in saved configs must remain stable: 1=Iran, 2=Kharej.
TUN=gre2027
DIR=/etc/gre-2027
STATE=$DIR/state
RULES=$DIR/rules
SYSCTL_FILE=/etc/sysctl.d/99-gre-2027.conf
UNIT=/etc/systemd/system/gre-2027.service
BIN=/usr/local/sbin/gre-2027
LOCK=/run/lock/gre-2027.lock
IRAN_TUN=10.200.0.2
FOREIGN_TUN=10.200.0.1
MTU_DEFAULT=1400

if [[ -t 1 && ${TERM:-dumb} != dumb && -z ${NO_COLOR:-} ]]; then
  R=$'\033[0m'; G=$'\033[1;32m'; Y=$'\033[1;33m'
  C=$'\033[1;36m'; E=$'\033[1;31m'; B=$'\033[1m'; D=$'\033[2m'
else R=; G=; Y=; C=; E=; B=; D=; fi

rule(){ printf '  %s%s%s\n' "$D" '----------------------------------------------------------' "$R"; }
info(){ printf '  %s[i]%s   %s\n' "$C" "$R" "$*"; }
ok(){ printf '  %s[OK]%s  %s\n' "$G" "$R" "$*"; }
warn(){ printf '  %s[!]%s   %s\n' "$Y" "$R" "$*"; }
die(){ printf '\n  %s[X]%s   %s\n\n' "$E" "$R" "$*" >&2; exit 1; }
root(){ [[ $EUID -eq 0 ]] || die 'In dastoor ra ba sudo ejra konid.'; }
need(){ command -v "$1" >/dev/null 2>&1 || die "Abzar-e mored niaz peyda nashod: $1"; }
banner(){
  printf '\n  %s+----------------------------------------------------------+%s\n' "$C" "$R"
  printf '  %s|%s  %s%-54s%s  %s|%s\n' "$C" "$R" "$B" 'G R E   /   2 0 2 7' "$R" "$C" "$R"
  printf '  %s|%s  %-54s  %s|%s\n' "$C" "$R" 'Tunnel Manager  |  Kharej <--> Iran' "$C" "$R"
  printf '  %s|%s  %-54s  %s|%s\n' "$C" "$R" "Version: $VERSION" "$C" "$R"
  printf '  %s+----------------------------------------------------------+%s\n\n' "$C" "$R"
}
step(){
  STEP=$((STEP+1))
  local bar='' i
  for ((i=1;i<=TOTAL;i++)); do
    if ((i<=STEP)); then bar+='#'; else bar+='-'; fi
  done
  printf '\n  %sMARHALE %02d/%02d  [%s]%s  %s%s%s\n' "$C" "$STEP" "$TOTAL" "$bar" "$R" "$B" "$1" "$R"
  rule
  printf '  %s\n\n' "$2"
}
phase(){ printf '\n  %sNASB %s/04%s  %s%s%s\n' "$C" "$1" "$R" "$B" "$2" "$R"; }
row(){ printf '  %-22s : %s\n' "$1" "$2"; }
ask(){
  local p="$1" d="${2:-}" v
  if [[ -n $d ]]; then
    printf '  %s> %s [%s]: %s' "$C" "$p" "$d" "$R" >&2
  else
    printf '  %s> %s: %s' "$C" "$p" "$R" >&2
  fi
  read -r v || die 'Voroodi ghat shod; edame neshod.'
  printf '%s' "${v:-$d}"
}
valid_ip(){ python3 -c 'import ipaddress,sys; ipaddress.IPv4Address(sys.argv[1])' "$1" >/dev/null 2>&1; }
# Limit length before arithmetic: prevents overflow and octal interpretation.
decimal(){
  local value="$1" min="$2" max="$3"
  [[ $value =~ ^[0-9]{1,5}$ ]] || return 1
  local n=$((10#$value))
  ((n >= min && n <= max)) || return 1
  printf '%s' "$n"
}
normalize_ports(){
  local value="$1" item port result='' count=0
  [[ -z $value ]] && return 0
  [[ $value =~ ^[0-9]+(,[0-9]+)*$ ]] || return 1
  local IFS=,
  local -a _ports
  read -r -a _ports <<< "$value"
  for item in "${_ports[@]}"; do
    port="$(decimal "$item" 1 65535)" || return 1
    [[ ",$result," != *",$port,"* ]] || return 1
    result+="${result:+,}$port"
    ((count+=1))
    ((count <= 15)) || return 1
  done
  printf '%s' "$result"
}
valid_ports(){ normalize_ports "$1" >/dev/null; }
contains_port(){ [[ ",$1," == *",$2,"* ]]; }
role_name(){ if [[ $ROLE == 1 ]]; then printf 'Server Iran'; else printf 'Server Kharej'; fi; }
wan_for(){ ip -4 route get "$1" 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}'; }
has_ipv4(){
  ip -o -4 addr show dev "$1" | awk -v ip="$2" '$3=="inet" {split($4,a,"/"); if(a[1]==ip) found=1} END{exit !found}'
}
has_tunnel_address(){
  ip -o -4 addr show dev "$TUN" | awk -v cidr="$LOCAL_TUN_IP/30" '$3=="inet" && $4==cidr {found=1} END{exit !found}'
}
tunnel_route_free(){
  # Reject overlapping routes except default routes; no network mutation.
  ip -j -4 route show table main | python3 -c 'import ipaddress,json,sys
target=ipaddress.IPv4Network("10.200.0.0/30")
for route in json.load(sys.stdin):
    dest=route.get("dst", "default")
    if dest!="default" and ipaddress.IPv4Network(dest,strict=False).overlaps(target):
        sys.exit(1)'
}
check_ssh_conflict(){
  [[ $ROLE == 1 ]] || return 0
  local port detected=''
  detected="$SSH_PORT"
  if [[ -n ${SSH_CONNECTION:-} ]]; then
    detected+=$'\n'"$(awk '{print $4}' <<< "$SSH_CONNECTION")"
  fi
  if command -v sshd >/dev/null 2>&1; then
    detected+=$'\n'"$(sshd -T 2>/dev/null | awk '$1=="port" {print $2}' || true)"
  fi
  if command -v ss >/dev/null 2>&1; then
    detected+=$'\n'"$(ss -H -lntp 2>/dev/null | awk '/"sshd"/ {n=split($4,a,":"); print a[n]}' || true)"
  fi
  while read -r port; do
    [[ -n $port ]] || continue
    if contains_port "$TCP_PORTS" "$port"; then die "Port-e SSH ($port) dar list-e TCP forwarding ast."; fi
  done <<< "$detected"
}
validate_state(){
  [[ $ROLE == 1 || $ROLE == 2 ]] || die 'Role-e config namotabar ast.'
  valid_ip "$LOCAL_PUBLIC_IP" && valid_ip "$REMOTE_PUBLIC_IP" && [[ $LOCAL_PUBLIC_IP != "$REMOTE_PUBLIC_IP" ]] || die 'IP-haye config namotabar hastand.'
  [[ $WAN_IF =~ ^[a-zA-Z0-9_.:-]+$ && $WAN_IF != "$TUN" ]] || die 'WAN interface namotabar ast.'
  TCP_PORTS="$(normalize_ports "$TCP_PORTS")" || die 'TCP ports namotabar hastand.'
  UDP_PORTS="$(normalize_ports "$UDP_PORTS")" || die 'UDP ports namotabar hastand.'
  [[ -n $TCP_PORTS || -n $UDP_PORTS ]] || die 'Hadaghal yek port lazem ast.'
  MTU="$(decimal "$MTU" 576 9000)" || die 'MTU namotabar ast.'
  [[ $ORIG_FORWARD == 0 || $ORIG_FORWARD == 1 ]] || die 'IPv4 forwarding state namotabar ast.'
  if [[ $ROLE == 1 ]]; then
    [[ $LOCAL_TUN_IP == "$IRAN_TUN" && $REMOTE_TUN_IP == "$FOREIGN_TUN" ]] || die 'Address-e tunnel namotabar ast.'
    SSH_PORT="$(decimal "$SSH_PORT" 1 65535)" || die 'Port-e SSH namotabar ast.'
    check_ssh_conflict
  else
    [[ $LOCAL_TUN_IP == "$FOREIGN_TUN" && $REMOTE_TUN_IP == "$IRAN_TUN" ]] || die 'Address-e tunnel namotabar ast.'
  fi
}


add_rule(){
  local table="$1"; shift
  local IFS=' '
  local rc=0
  iptables -w -t "$table" -C "$@" >/dev/null 2>&1 || rc=$?
  if [[ ${RULE_MODE:-apply} == check ]]; then
    if ((rc != 0)); then warn "Rule missing / check failed: $table $*"; ((RULE_MISSING+=1)); fi
    return 0
  fi
  ((rc <= 1)) || die "Barresi firewall namovafagh: $table"
  if ((rc == 1)); then
    iptables -w -t "$table" -I "$@"
    local record="$table|$*"
    if ! grep -Fxq -- "$record" "$RULES"; then
      if ! printf '%s\n' "$record" >> "$RULES"; then
        iptables -w -t "$table" -D "$@" || warn 'Rule ezafe shod vali sabt va hazf namovafagh bood.'
        die 'Sabt-e firewall rule namovafagh bood.'
      fi
    fi
  fi
}
remove_rules(){
  [[ -f $RULES ]] || return 0
  local table args failed=0 check_rc key
  local -A seen=()
  while IFS='|' read -r table args; do
    [[ -n $table && -n $args ]] || continue
    key="$table|$args"
    [[ ! ${seen[$key]+x} ]] || continue
    seen[$key]=1
    local -a a=()
    local IFS=' '
    read -r -a a <<< "$args"
    check_rc=0
    iptables -w -t "$table" -C "${a[@]}" >/dev/null 2>&1 || check_rc=$?
    if ((check_rc == 0)); then
      iptables -w -t "$table" -D "${a[@]}" || failed=1
    elif ((check_rc != 1)); then failed=1; fi
  done < "$RULES"
  return "$failed"
}
save_state(){
  install -d -m 700 "$DIR"
  umask 077
  cat > "$STATE" <<EOF_STATE
ROLE='$ROLE'
LOCAL_PUBLIC_IP='$LOCAL_PUBLIC_IP'
REMOTE_PUBLIC_IP='$REMOTE_PUBLIC_IP'
WAN_IF='$WAN_IF'
LOCAL_TUN_IP='$LOCAL_TUN_IP'
REMOTE_TUN_IP='$REMOTE_TUN_IP'
SSH_PORT='$SSH_PORT'
TCP_PORTS='$TCP_PORTS'
UDP_PORTS='$UDP_PORTS'
MTU='$MTU'
ORIG_FORWARD='$ORIG_FORWARD'
EOF_STATE
  chmod 600 "$STATE"
  : > "$RULES"; chmod 600 "$RULES"
}
load_state(){
  [[ -f $STATE ]] || die 'File-e tanzimat-e zakhire shode peyda nashod.'
  [[ ! -L $STATE && $(stat -c '%u:%a' "$STATE") == 0:600 ]] || die 'Permission-e file-e config bayad 600 bashad.'
  # Root-owned 0600 state generated by this script only.
  # shellcheck disable=SC1090
  source "$STATE"
}
set_forwarding(){
  printf '# Managed by GRE 2027\nnet.ipv4.ip_forward = 1\n' > "$SYSCTL_FILE"
  chmod 644 "$SYSCTL_FILE"
  sysctl -w net.ipv4.ip_forward=1 >/dev/null
}
matches_tunnel(){
  ip tunnel show "$TUN" 2>/dev/null | awk -v name="$TUN:" -v peer="$REMOTE_PUBLIC_IP" -v addr="$LOCAL_PUBLIC_IP" '
    $1 == name && $2 == "gre/ip" {
      for (i=3; i<NF; i++) {
        if ($i=="remote") remote=$(i+1)
        if ($i=="local") local_ip=$(i+1)
      }
      if (remote==peer && local_ip==addr) found=1
    }
    END {exit !found}'
}
guard_tunnel(){
  if ip link show dev "$TUN" >/dev/null 2>&1; then
    matches_tunnel || die "Noe interface ya IP-haye $TUN ba config yeki nist. Amaliat motevaghef shod."
  fi
}
tunnel_up(){
  if ip link show dev "$TUN" >/dev/null 2>&1; then
    guard_tunnel
    ip tunnel change "$TUN" mode gre local "$LOCAL_PUBLIC_IP" remote "$REMOTE_PUBLIC_IP" ttl 255
  else
    ip tunnel add "$TUN" mode gre local "$LOCAL_PUBLIC_IP" remote "$REMOTE_PUBLIC_IP" ttl 255
  fi
  ip link set dev "$TUN" mtu "$MTU" up
  ip addr replace "$LOCAL_TUN_IP/30" dev "$TUN"
}
apply_iran(){
  if [[ -n $TCP_PORTS ]]; then
    add_rule nat PREROUTING -i "$WAN_IF" -d "$LOCAL_PUBLIC_IP" -p tcp -m multiport --dports "$TCP_PORTS" -j DNAT --to-destination "$REMOTE_TUN_IP"
    add_rule filter FORWARD -i "$WAN_IF" -o "$TUN" -p tcp -d "$REMOTE_TUN_IP" -m multiport --dports "$TCP_PORTS" -j ACCEPT
  fi
  if [[ -n $UDP_PORTS ]]; then
    add_rule nat PREROUTING -i "$WAN_IF" -d "$LOCAL_PUBLIC_IP" -p udp -m multiport --dports "$UDP_PORTS" -j DNAT --to-destination "$REMOTE_TUN_IP"
    add_rule filter FORWARD -i "$WAN_IF" -o "$TUN" -p udp -d "$REMOTE_TUN_IP" -m multiport --dports "$UDP_PORTS" -j ACCEPT
  fi
  add_rule nat POSTROUTING -o "$TUN" -d "$REMOTE_TUN_IP" -m conntrack --ctstate DNAT -j MASQUERADE
  add_rule filter FORWARD -i "$TUN" -o "$WAN_IF" -s "$REMOTE_TUN_IP" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
}
apply_foreign(){
  # Xray is a local service on the foreign host; these packets use INPUT, not FORWARD.
  if [[ -n $TCP_PORTS ]]; then
    add_rule filter INPUT -i "$TUN" -s "$REMOTE_TUN_IP" -p tcp -m multiport --dports "$TCP_PORTS" -j ACCEPT
  fi
  if [[ -n $UDP_PORTS ]]; then
    add_rule filter INPUT -i "$TUN" -s "$REMOTE_TUN_IP" -p udp -m multiport --dports "$UDP_PORTS" -j ACCEPT
  fi
}
apply_config(){
  root; need ip; need iptables; need sysctl; need stat; need grep
  load_state
  validate_state
  [[ -f $RULES && ! -L $RULES ]] || die 'File-e firewall rules namotabar ast.'
  [[ $(wan_for "$REMOTE_PUBLIC_IP") == "$WAN_IF" ]] || die 'Masir-e WAN taghir karde ast. Config ra check konid.'
  has_ipv4 "$WAN_IF" "$LOCAL_PUBLIC_IP" || die 'IP public-e local rooye WAN peyda nashod.'
  if ! ip link show dev "$TUN" >/dev/null 2>&1; then tunnel_route_free || die 'Subnet-e tunnel ba route-haye mojood tadakhol darad.'; fi
  guard_tunnel
  add_rule filter INPUT -i "$WAN_IF" -s "$REMOTE_PUBLIC_IP" -d "$LOCAL_PUBLIC_IP" -p 47 -j ACCEPT
  tunnel_up
  if [[ $ROLE == 1 ]]; then set_forwarding; apply_iran; else apply_foreign; fi
  ok "Tunnel-e $TUN ba movafaghiat tanzim shod."
  if [[ $ROLE == 1 ]]; then info "SSH rooye TCP/$SSH_PORT az DNAT mostasna ast. Default Route taghir nakarde ast."; else info 'Tanzimat-e SSH va route-haye Server Kharej bedoon taghir baghi mande-and.'; fi
}
install_config(){
  root
  for c in ip iptables sysctl python3 awk stat systemctl install grep flock; do need "$c"; done
  [[ -f $0 && $0 != /dev/* ]] || die 'Ghabl az ejra, gre.sh ra be onvan-e yek file-e local zakhire konid.'
  exec 9>"$LOCK"
  flock -n 9 || die 'Yek amaliat-e digar dar hale ejra ast.'
  [[ ! -e $STATE ]] || die 'GRE 2027 ghablan rooye in server nasb shode ast.'
  [[ ! -e $DIR && ! -L $DIR ]] || die "Masir-e $DIR az ghabl vojood darad; aval vaziyat ra check konid."
  [[ ! -e $SYSCTL_FILE && ! -L $SYSCTL_FILE ]] || die "File-e $SYSCTL_FILE az ghabl vojood darad va baznevisi nemishavad."
  [[ ! -e $UNIT && ! -L $UNIT && ! -e $BIN && ! -L $BIN ]] || die 'File-e service ya masir-e nasb az ghabl vojood darad. Hich file-i taghir nakard.'
  [[ ! -e /sys/class/net/$TUN ]] || die "Interface-e $TUN az ghabl vojood darad va taghir dade nemishavad."

  banner
  info 'Barresi-e avaliye movafagh bood: root, abzarha va masirhaye nasb.'
  info 'Hich package-i nasb nemishavad. Default Route va tanzimat-e SSH taghir nemikonand.'
  STEP=0
  TOTAL=7

  step 'Entekhab-e noe server' 'Aval Server Kharej ra nasb konid, sepas Server Iran.'
  printf '  %s1:%s Server Kharej  %s(pishnahadi baraye shoroo)%s\n' "$G" "$R" "$D" "$R"
  printf '  %s2:%s Server Iran\n' "$C" "$R"
  printf '  %s0:%s Khorooj\n\n' "$D" "$R"
  case "$(ask 'Entekhab')" in
    1) ROLE=2;;
    2) ROLE=1;;
    0) info 'Nasb laghv shod.'; return 0;;
    *) die 'Faghat 1, 2 ya 0 ra vared konid.';;
  esac
  ok "$(role_name) entekhab shod."

  step 'IP public-e server-ha' 'Aval IP public-e in server va sepas IP public-e server-e moghabel ra vared konid. In IP-ha noghat-e GRE ra moshakhas mikonand.'
  LOCAL_PUBLIC_IP="$(ask 'IP public-e in server')"
  REMOTE_PUBLIC_IP="$(ask 'IP public-e server-e moghabel')"
  valid_ip "$LOCAL_PUBLIC_IP" || die 'IP public-e in server sahih nist.'
  valid_ip "$REMOTE_PUBLIC_IP" || die 'IP public-e server-e moghabel sahih nist.'
  [[ $LOCAL_PUBLIC_IP != "$REMOTE_PUBLIC_IP" ]] || die 'IP public-e har do server yeksan ast.'
  WAN_IF="$(wan_for "$REMOTE_PUBLIC_IP")"
  [[ $WAN_IF =~ ^[a-zA-Z0-9_.:-]+$ && $WAN_IF != "$TUN" ]] || die 'Interface-e network baraye ersal be server-e moghabel peyda nashod.'
  has_ipv4 "$WAN_IF" "$LOCAL_PUBLIC_IP" || die 'IP public-e local rooye WAN vojood nadarad. In installer baraye IPv4 mostaghim ast.'
  tunnel_route_free || die 'Subnet-e 10.200.0.0/30 ba route-haye mojood tadakhol darad ya route check namovafagh bood.'
  ok "WAN: $WAN_IF | IP local check shod."


  step 'Tanzimat-e MTU tunnel' 'MTU size-e packet dar GRE ra moshakhas mikonad. Meghdar-e pishfarz-e 1400 baraye kahesh-e fragmentation pishnahad mishavad.'
  MTU="$(ask 'Tanzimat-e MTU tunnel' "$MTU_DEFAULT")"
  MTU="$(decimal "$MTU" 576 9000)" || die 'MTU bayad bein 576 ta 9000 bashad.'

  step 'Port-haye TCP V2Ray' 'Faghat port-haye TCP inbound ke dar Xray-e Server Kharej tarif shode-and vared konid. Port-e SSH ra hargez ezafe nakonid.'
  TCP_PORTS="$(ask 'Port-haye TCP inbound V2Ray (mesal: 443,8443; khali= hich kodam)')"
  TCP_PORTS="$(normalize_ports "$TCP_PORTS")" || die 'List-e port-haye TCP eshtebah ast. Port-ha ra ba comma joda konid (hadaksar 15 port).'

  step 'Port-haye UDP V2Ray' 'UDP ekhtiari ast. Agar inbound-e Xray niaz be UDP nadarad, in ghesmat ra khali bezarid.'
  UDP_PORTS="$(ask 'Port-haye UDP inbound V2Ray (ekhtiari; khali= hich kodam)')"
  UDP_PORTS="$(normalize_ports "$UDP_PORTS")" || die 'List-e port-haye UDP eshtebah ast. Port-ha ra ba comma joda konid (hadaksar 15 port).'

  [[ -n $TCP_PORTS || -n $UDP_PORTS ]] || die 'Hadaghal yek port TCP ya UDP lazem ast.'

  if [[ $ROLE == 1 ]]; then
    step 'Mohafezat az SSH' 'Port-e SSH ke ba an Server Iran ra modiriat mikonid vared konid. Agar in port dar list-e TCP bashad, GRE 2027 an ra rad mikonad.'
    LOCAL_TUN_IP=$IRAN_TUN
    REMOTE_TUN_IP=$FOREIGN_TUN
    SSH_PORT="$(ask 'Port-e SSH dar Server Iran' 22)"
    SSH_PORT="$(decimal "$SSH_PORT" 1 65535)" || die 'Port-e SSH sahih nist.'
    check_ssh_conflict
  else
    step 'Address-dehi-e tunnel' 'Server Kharej az 10.200.0.1/30 va Server Iran az 10.200.0.2/30 estefade mikonad.'
    LOCAL_TUN_IP=$FOREIGN_TUN
    REMOTE_TUN_IP=$IRAN_TUN
    SSH_PORT=''
  fi

  ORIG_FORWARD="$(sysctl -n net.ipv4.ip_forward)"
  [[ $ORIG_FORWARD == 0 || $ORIG_FORWARD == 1 ]] || die 'Meghdar-e IPv4 forwarding gheiremontazere ast.'

  step 'Barresi va taeed nahayi' 'Kholase ra daghigh check konid. Taghirat-e network va firewall faghat ba vared kardan YES shoroo mishavad.'
  warn 'Faghat port-haye entekhab shode V2Ray forward mishavand. SSH va Default Route mostasna hastand.'
  printf '\n  %sKHOLASE NASB%s\n' "$B" "$R"
  rule
  row 'Noe server' "$(role_name)"
  row 'IP public-e server' "$LOCAL_PUBLIC_IP"
  row 'IP public-e peer' "$REMOTE_PUBLIC_IP"
  row 'Interface WAN' "$WAN_IF"
  row 'IP tunnel-e server' "$LOCAL_TUN_IP/30"
  row 'IP tunnel-e peer' "$REMOTE_TUN_IP/30"
  row 'Port-haye TCP' "${TCP_PORTS:-nadard}"
  row 'Port-haye UDP' "${UDP_PORTS:-nadard}"
  row 'Port-e SSH' "${SSH_PORT:-marboot nist}"
  row 'MTU' "$MTU"
  row 'Default Route' 'bedoon taghir'
  row 'SSH config' 'bedoon taghir'
  rule
  local confirm
  confirm="$(ask 'Baraye nasb YES ra vared konid')"
  [[ $confirm == YES ]] || { info 'Nasb laghv shod; hich taghir-e network anjam nashod.'; return 0; }

  trap 'rollback_install "$?"' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  phase 01 'Zakhire tanzimat va service'
  save_state
  install -m 0755 "$0" "$BIN"
  cat > "$UNIT" <<EOF_UNIT
[Unit]
Description=GRE 2027 tunnel configuration
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=$BIN --apply
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF_UNIT
  chmod 644 "$UNIT"
  systemctl daemon-reload

  ok 'Config va systemd service sakhte shod.'
  phase 02 'Faal-sazi tunnel va firewall'
  systemctl enable --now gre-2027.service
  ok 'Service start shod.'
  phase 03 'Barresi vaziyat-e nasb'
  systemctl is-active --quiet gre-2027.service
  ip link show dev "$TUN" >/dev/null
  ok 'Service va interface faal hastand.'
  phase 04 'Natije'
  trap - EXIT INT TERM
  rule
  ok 'NASB BA MOVAFAGHIAT TAMAM SHOD'
  row 'Noe server' "$(role_name)"
  row 'Interface' "$TUN"
  row 'Ejra pas az reboot' 'faal'
  row 'Vaziyat' 'tunnel-e local faal'
  rule
  info 'Ghadam-e baad: nasb rooye server-e digar ba tanzimat-e motabegh.'
  info 'Test-e ertebat-e do server (momken ast peer hanooz nasb nashode bashad):'
  peer_probe || true
  info 'Modiriat: sudo gre-2027 --status | --check | --update | --remove'
}
rollback_install(){
  local rc="$1" failed=0
  trap - EXIT INT TERM
  ((rc != 0)) || return 0
  set +e
  warn 'Nasb namovafagh bood; dar hale bazgardani...'
  if [[ -f $UNIT ]]; then systemctl disable --now gre-2027.service >/dev/null 2>&1 || failed=1; fi
  remove_rules || failed=1
  if ip link show dev "$TUN" >/dev/null 2>&1; then matches_tunnel && ip tunnel del "$TUN" || failed=1; fi
  if [[ $ROLE == 1 ]]; then
    rm -f "$SYSCTL_FILE" || failed=1
    sysctl -w "net.ipv4.ip_forward=$ORIG_FORWARD" >/dev/null || failed=1
  fi
  if ((failed == 0)); then
    rm -f "$UNIT" "$BIN" "$STATE" "$RULES" || failed=1
    rmdir "$DIR" 2>/dev/null || true
    systemctl daemon-reload || failed=1
  fi
  if ((failed == 0)); then ok 'Taghirat-e nasb bazgardani shod.'; else warn 'Bazgardani kamel nashod; config va log-ha ra check konid.'; fi
  exit "$rc"
}

# Read-only end-to-end GRE probe. No Internet download or configuration changes.
# Exit 0 = all replies received; 2 = degraded or not confirmed.
peer_probe(){
  local output rc=0 loss
  if ! command -v ping >/dev/null 2>&1; then
    warn 'GRE peer: UNKNOWN (iputils-ping nasb nist).'
    return 2
  fi
  output="$(LC_ALL=C ping -n -q -I "$TUN" -c 5 -W 2 "$REMOTE_TUN_IP" 2>&1)" || rc=$?
  printf '%s\n' "$output"
  loss="$(awk -F, '/packet loss/ {for(i=1;i<=NF;i++) if($i ~ /% packet loss/){gsub(/^[[:space:]]+|% packet loss.*/, "", $i); print $i; exit}}' <<< "$output")"
  if [[ $rc == 0 && $loss == 0 ]]; then
    ok 'GRE peer: CONNECTED (0% packet loss).'
    return 0
  fi
  if [[ $rc == 0 && -n $loss ]]; then
    warn "GRE peer: DEGRADED ($loss% packet loss)."
  else
    warn 'GRE peer: NOT CONFIRMED (timeout, ICMP filter ya peer unavailable).'
  fi
  return 2
}
status(){
  root; banner
  for c in ip systemctl python3 awk stat; do need "$c"; done
  if [[ ! -f $STATE ]]; then
    warn 'NOT INSTALLED: GRE 2027 config peyda nashod.'
    if ip link show dev vatan-m2 >/dev/null 2>&1; then
      warn 'Legacy vatan-m2 interface mojood ast; GRE 2027 an ra modiriat nemikonad.'
    fi
    return 1
  fi
  load_state
  local problems=0
  rule
  row 'Version' "$VERSION"
  row 'Noe server' "$(role_name)"
  row 'IP public-e local' "$LOCAL_PUBLIC_IP"
  row 'IP public-e peer' "$REMOTE_PUBLIC_IP"
  row 'IP GRE local' "$LOCAL_TUN_IP/30"
  row 'IP GRE peer' "$REMOTE_TUN_IP"
  row 'Port-haye TCP' "${TCP_PORTS:-nadard}"
  row 'Port-haye UDP' "${UDP_PORTS:-nadard}"
  row 'MTU config' "$MTU"
  if systemctl is-active --quiet gre-2027.service; then ok 'Service: ACTIVE'; else warn 'Service: INACTIVE'; problems=1; fi
  if systemctl is-enabled --quiet gre-2027.service; then ok 'Auto-start: ENABLED'; else warn 'Auto-start: DISABLED'; problems=1; fi
  if matches_tunnel && has_tunnel_address &&
    ip -j link show dev "$TUN" | python3 -c 'import json,sys; a=json.load(sys.stdin)[0]; sys.exit(not ("UP" in a["flags"] and a["mtu"]==int(sys.argv[1])))' "$MTU"; then
    ok 'Local GRE: UP (endpoints, IP va MTU sahih).'
    ip -s link show dev "$TUN" || true
  else
    warn 'Local GRE: DOWN / CONFIG MISMATCH.'
    return 1
  fi
  rule
  local rc=0
  peer_probe || rc=$?
  info 'Test-e GRE be mani-e test-e kamel-e service TCP/UDP nist. Baraye check: gre-2027 --check'
  ((problems == 0)) || return 1
  return "$rc"
}
check_config(){
  root
  for c in ip iptables sysctl systemctl python3 awk stat grep; do need "$c"; done
  banner; load_state; validate_state
  local problems=0 unknown=0 RULE_MODE=check RULE_MISSING=0
  printf '  %sCHECK / SALAMAT TUNNEL%s\n' "$B" "$R"; rule
  row 'Noe server' "$(role_name)"
  row 'IP peer public' "$REMOTE_PUBLIC_IP"
  row 'IP peer GRE' "$REMOTE_TUN_IP"
  if systemctl is-active --quiet gre-2027.service; then ok 'Service faal ast.'; else warn 'Service faal nist.'; ((problems+=1)); fi
  if systemctl is-enabled --quiet gre-2027.service; then ok 'Auto-start faal ast.'; else warn 'Auto-start faal nist.'; ((problems+=1)); fi
  if matches_tunnel && has_tunnel_address; then
    ok 'GRE endpoint va IP/30 sahih ast.'
  else warn 'GRE endpoint ya IP/30 namotabar ast.'; ((problems+=1)); fi
  if ip -j link show dev "$TUN" | python3 -c 'import json,sys; a=json.load(sys.stdin)[0]; sys.exit(not ("UP" in a["flags"] and a["mtu"]==int(sys.argv[1])))' "$MTU"; then
    ok 'Interface UP va MTU sahih ast.'
  else warn 'Interface ya MTU namotabar ast.'; ((problems+=1)); fi
  if [[ $(wan_for "$REMOTE_PUBLIC_IP") == "$WAN_IF" ]] && has_ipv4 "$WAN_IF" "$LOCAL_PUBLIC_IP"; then
    ok 'WAN va IP public sahih ast.'
  else warn 'WAN ya IP public taghir karde ast.'; ((problems+=1)); fi
  if [[ $(wan_for "$REMOTE_TUN_IP") == "$TUN" ]]; then ok 'Masir-e peer az tunnel ast.'; else warn 'Masir-e peer GRE sahih nist.'; ((problems+=1)); fi
  if [[ $ROLE == 1 ]]; then
    if [[ $(sysctl -n net.ipv4.ip_forward) == 1 ]]; then ok 'IPv4 forwarding faal ast.'; else warn 'IPv4 forwarding faal nist.'; ((problems+=1)); fi
  fi
  add_rule filter INPUT -i "$WAN_IF" -s "$REMOTE_PUBLIC_IP" -d "$LOCAL_PUBLIC_IP" -p 47 -j ACCEPT
  if [[ $ROLE == 1 ]]; then apply_iran; else apply_foreign; fi
  if ((RULE_MISSING == 0)); then ok 'Firewall rule-ha mojood hastand.'; else warn "$RULE_MISSING rule gheyre faal ya namotabar ast."; ((problems+=1)); fi
  rule
  if ! command -v ping >/dev/null 2>&1; then
    warn 'Ping nasb nist (iputils-ping).'
    unknown=1
  elif ping -n -I "$TUN" -c 2 -W 2 "$REMOTE_TUN_IP" >/dev/null 2>&1; then
    ok 'Peer GRE be ping pasokh dad.'
  else
    warn 'Peer GRE ping nadad; momken ast ICMP masdood bashad.'
    unknown=1
  fi
  if [[ -n $TCP_PORTS ]]; then
    local port target="$LOCAL_TUN_IP" probe_device=""
    if [[ $ROLE == 1 ]]; then target="$REMOTE_TUN_IP"; probe_device="$TUN"; fi
    local IFS=,
    local -a ports
    read -r -a ports <<< "$TCP_PORTS"
    for port in "${ports[@]}"; do
      if python3 -c 'import socket,sys
target,port,dev=sys.argv[1:]
with socket.socket(socket.AF_INET,socket.SOCK_STREAM) as s:
    s.settimeout(2)
    if dev:
        s.setsockopt(socket.SOL_SOCKET,socket.SO_BINDTODEVICE,dev.encode()+bytes(1))
    s.connect((target,int(port)))' "$target" "$port" "$probe_device" >/dev/null 2>&1; then
        if [[ $ROLE == 1 ]]; then
          ok "TCP/$port: peer az tarighe $TUN dar dastres ast ($target)"
        else
          ok "TCP/$port: service local dar dastres ast ($target)"
        fi
      else
        warn "TCP/$port: service not reachable ($target)"
        ((problems+=1))
      fi
    done
  fi
  [[ -z $UDP_PORTS ]] || info 'UDP: test-e amali ba client-e protocol lazem ast.'
  info 'Test-e konekshan az internet be IP public-e Iran joda anjam shavad.'
  rule
  if ((problems)); then warn 'Natije: moshkel peyda shod.'; return 1; fi
  if ((unknown)); then warn 'Natije: local OK; ertebat ICMP taeed nashod.'; return 2; fi
  ok 'Natije: check-haye mojood movafagh boodand.'
}
repair_config(){
  root; need flock; need systemctl; need ip
  exec 9>"$LOCK"; flock -n 9 || die 'Yek amaliat-e digar dar hale ejra ast.'
  load_state; validate_state
  [[ $(wan_for "$REMOTE_PUBLIC_IP") == "$WAN_IF" ]] || die 'WAN taghir karde ast; repair motevaghef shod.'
  has_ipv4 "$WAN_IF" "$LOCAL_PUBLIC_IP" || die 'IP public-e local rooye WAN peyda nashod.'
  if ! ip link show dev "$TUN" >/dev/null 2>&1; then tunnel_route_free || die 'Route-e tunnel ba network-e mojood tadakhol darad.'; fi
  guard_tunnel
  warn 'Service dobare ejra mishavad. Momken ast tunnel lahze-i mokhtal shavad.'
  local confirm
  confirm="$(ask 'Baraye repair REPAIR ra vared konid')"
  [[ $confirm == REPAIR ]] || { info 'Repair laghv shod.'; return 0; }
  systemctl enable gre-2027.service
  systemctl restart gre-2027.service
  systemctl is-active --quiet gre-2027.service
  ip link show dev "$TUN" >/dev/null
  ok 'Repair-e local tamam shod. Baraye test-e peer: sudo gre-2027 --check'
}

# A binary-only update does not flush rules, remove the interface or restart the service.
# Keep one previous executable for manual rollback. Existing state/rules stay unchanged.
check_installed(){
  [[ -f $BIN && ! -L $BIN && -f $UNIT && ! -L $UNIT ]] || die 'Nasb-e mojood peyda nashod; aval --install.'
  [[ -f $RULES && ! -L $RULES ]] || die 'File-e rule-ha peyda nashod ya namotabar ast.'
  load_state
}
swap_binary(){
  local candidate="$1" backup="$DIR/previous.sh" new='' previous='' saved_backup=''
  [[ -f $candidate && ! -L $candidate ]] || die 'File-e version namotabar ast.'
  bash -n "$candidate" || die 'Bash syntax namovafagh bood.'
  if cmp -s "$candidate" "$BIN"; then ok 'Hamin version az ghabl nasb shode ast.'; return 0; fi
  [[ ! -L $backup ]] || die 'Masir-e backup namotabar ast.'
  # Both staging files share the destination filesystem for atomic rename.
  new="$(mktemp "$BIN.new.XXXXXX")"
  previous="$(mktemp "$DIR/previous.XXXXXX")" || { rm -f "$new"; return 1; }
  if ! install -m 0755 "$candidate" "$new" || ! install -m 0700 "$BIN" "$previous"; then
    rm -f "$new" "$previous"; die 'Amade-sazi update namovafagh bood; version-e faal taghir nakard.'
  fi
  if [[ -f $backup ]]; then
    saved_backup="$(mktemp "$DIR/saved-backup.XXXXXX")" || { rm -f "$new" "$previous"; return 1; }
    if ! install -m 0700 "$backup" "$saved_backup"; then rm -f "$new" "$previous" "$saved_backup"; die 'Hefz-e backup-e ghabli namovafagh bood.'; fi
  fi
  if ! mv -fT "$previous" "$backup"; then rm -f "$new" "$previous" ${saved_backup:+"$saved_backup"}; die 'Zakhire backup namovafagh bood.'; fi
  if ! mv -fT "$new" "$BIN"; then
    rm -f "$new"
    if [[ -n $saved_backup ]]; then mv -fT "$saved_backup" "$backup" || warn "Backup-e ghabli dar $saved_backup ast."; fi
    die 'Jaygozini namovafagh bood; version-e faal taghir nakard.'
  fi
  if [[ -n $saved_backup ]]; then rm -f "$saved_backup"; fi
  ok 'File-e ejraye jadid jaygozin shod; config va tunnel dast-nazade hastand.'
}
update_config(){
  root
  for c in bash flock stat install mktemp cmp mv; do need "$c"; done
  exec 9>"$LOCK"; flock -n 9 || die 'Yek amaliat-e digar dar hale ejra ast.'
  check_installed
  local source_file="${1:-$0}" downloaded='' confirm candidate_version
  # Calling the installed command downloads main; a freshly downloaded script can update itself.
  if [[ $source_file -ef $BIN ]]; then
    need curl
    downloaded="$(mktemp)"
    UPDATE_DOWNLOAD="$downloaded"
    trap 'rm -f -- "${UPDATE_DOWNLOAD:-}"' EXIT
    if ! curl -fsSL --proto '=https' --connect-timeout 15 --max-time 60 "$DOWNLOAD_URL" -o "$downloaded"; then
      rm -f "$downloaded"; trap - EXIT; die 'Download namovafagh bood; nasb-e faal taghir nakard.'
    fi
    source_file="$downloaded"
  fi
  [[ -f $source_file ]] || die 'File-e update peyda nashod.'
  bash -n "$source_file" || die 'Syntax-e version-e jadid namotabar ast.'
  # Inspect metadata as text. Never execute the candidate to identify it.
  candidate_version="$(awk -F= '
    /^APP=GRE-2027$/ {app++}
    /^VERSION=[0-9]+([.][0-9]+)+$/ {version=$2; count++}
    END {if (app!=1 || count!=1) exit 1; print version}
  ' "$source_file")" || die 'File-e download shode GRE 2027 nist.'
  banner; row 'Version-e jadid' "$candidate_version"
  info 'Update faghat file-e ejra ra avaz mikonad; service restart nemishavad.'
  confirm="$(ask 'Baraye update UPDATE ra vared konid')"
  if [[ $confirm == UPDATE ]]; then swap_binary "$source_file"; else info 'Update laghv shod.'; fi
  if [[ -n $downloaded ]]; then rm -f "$downloaded"; trap - EXIT; fi
  info 'Baraye ejraye dobare config: sudo gre-2027 --repair (ekhtiari).'
}
rollback_config(){
  root; need flock; need stat; need cmp; need mktemp; need install; need mv
  exec 9>"$LOCK"; flock -n 9 || die 'Yek amaliat-e digar dar hale ejra ast.'
  check_installed
  local backup="$DIR/previous.sh" confirm
  [[ -f $backup && ! -L $backup ]] || die 'Backup-e version-e ghabli peyda nashod.'
  confirm="$(ask 'Baraye bazgasht ROLLBACK ra vared konid')"
  [[ $confirm == ROLLBACK ]] || { info 'Rollback laghv shod.'; return 0; }
  swap_binary "$backup"
  ok 'Version-e ghabli bazgasht; service restart nashod.'
}

remove_config(){
  root; need ip; need iptables; need sysctl; need systemctl; need flock; need stat
  exec 9>"$LOCK"
  flock -n 9 || die 'Yek amaliat-e digar dar hale ejra ast.'
  load_state
  [[ $ROLE == 1 || $ROLE == 2 ]] || die 'Role-e config namotabar ast.'
  [[ $ORIG_FORWARD == 0 || $ORIG_FORWARD == 1 ]] || die 'IPv4 forwarding state namotabar ast.'
  [[ -f $RULES && ! -L $RULES ]] || die 'File-e firewall rules namotabar ast.'
  warn 'Faghat ghavanin-e firewall ke tavasot GRE 2027 sabt shode-and hazf mishavand.'
  local confirm
  confirm="$(ask 'Baraye hazf DELETE ra vared konid')"
  [[ $confirm == DELETE ]] || { info 'Hazf laghv shod.'; return 0; }
  guard_tunnel
  systemctl disable --now gre-2027.service
  remove_rules || die 'Hazf-e firewall kamel nashod; config hefz shod.'
  if ip link show dev "$TUN" >/dev/null 2>&1; then
    guard_tunnel
    ip tunnel del "$TUN"
  fi
  if [[ $ROLE == 1 ]]; then rm -f "$SYSCTL_FILE"; sysctl -w "net.ipv4.ip_forward=$ORIG_FORWARD" >/dev/null; fi
  rm -f "$UNIT" "$BIN" "$STATE" "$RULES" "$DIR/previous.sh"; rmdir "$DIR" 2>/dev/null || true
  systemctl daemon-reload
  ok 'GRE tunnel va tanzimat-e modiriat shode tavasot GRE 2027 hazf shodand.'
  if [[ $ROLE == 1 ]]; then info "IPv4 forwarding be meghdar-e ghabli ($ORIG_FORWARD) bazgasht."; fi
}
main(){
  case "${1:-}" in
    --install) install_config;;
    --apply) apply_config;;
    --status) status;;
    --check) check_config;;
    --repair) repair_config;;
    --update) update_config;;
    --rollback) rollback_config;;
    --version) printf "%s %s\n" "$APP" "$VERSION";;
    --remove) remove_config;;
    --help|-h) banner; printf '%s\n' '  --install   Nasb' '  --status    Vaziyat' '  --check     Test-e local va peer' '  --repair    Ejraye dobare config' '  --update    Update ba hefz-e config' '  --rollback  Bazgasht-e version' '  --remove    Hazf' '  --version   Version';;
    '') banner; printf '  1: Nasb-e GRE tunnel\n  2: Vaziyat-e tunnel\n  3: Hazf-e GRE 2027\n  4: Check-e tunnel\n  5: Repair\n  6: Update\n  7: Rollback\n  0: Khorooj\n\n'; case "$(ask 'Entekhab')" in 1) install_config;; 2) status;; 3) remove_config;; 4) check_config;; 5) repair_config;; 6) update_config;; 7) rollback_config;; 0) return 0;; *) die 'Gozine namotabar ast.';; esac;;
    *) die 'Gozine nashenakhte ast. Baraye rahnama --help ra ejra konid.';;
  esac
}
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
