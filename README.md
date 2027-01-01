<div align="center">

# GRE 2027

**Tunnel Manager · Server Kharaj ↔ Server Iran**

Nasb-e GRE tunnel ba yek dastoor, rahnamaye Finglish va forwarding-e port-haye entekhab shode.

[![Tests](https://github.com/Mahdibr77/GRE-2027/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/Mahdibr77/GRE-2027/actions/workflows/test.yml)
![Ubuntu](https://img.shields.io/badge/Ubuntu-22.04%20%7C%2024.04-E95420?logo=ubuntu&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-Installer-4EAA25?logo=gnubash&logoColor=white)

[**Nasb**](#nasb-ba-yek-dastoor) · [Marhale-ha](#marhale-haye-nasb) · [Modiriat](#modiriat) · [Troubleshooting](#troubleshooting)

</div>

---

## Nasb ba yek dastoor

In dastoor ra aval rooye **Server Kharaj** va sepas rooye **Server Iran** ejra konid. Installer-e akharin version az branch-e `main` download mishavad va file-e movaghat dar payan pak mishavad.

```bash
sudo bash -c 'set -Eeuo pipefail; f="$(mktemp)"; trap '\''rm -f "$f"'\'' EXIT; curl -fsSL https://raw.githubusercontent.com/Mahdibr77/GRE-2027/main/gre.sh -o "$f"; chmod 700 "$f"; "$f" --install'
```

> [!IMPORTANT]
> Script-e public ra ghabl az ejraye root check konid. Baraye server-e remote, console-e rescue-e provider ra dar dastres dashte bashid. Installer package nasb nemikonad va hargez default route ra avaz nemikonad.

<table>
<tr>
<td width="50%" valign="top">

### 1. Server Kharaj

- Gozine `1` ra entekhab konid.
- IP public-e Kharaj va IP public-e Iran ra vared konid.
- Port-haye inbound Xray ra tarif konid.
- Kholase ra check konid va `YES` bezanid.

</td>
<td width="50%" valign="top">

### 2. Server Iran

- Gozine `2` ra entekhab konid.
- IP public-e Iran va IP public-e Kharaj ra vared konid.
- Haman port-ha va MTU ra vared konid.
- Port-e SSH ra daghigh vared konid va `YES` bezanid.

</td>
</tr>
</table>

## Namaye installer

```text
  +----------------------------------------------------------+
  |  G R E   /   2 0 2 7                                     |
  |  Tunnel Manager  |  Kharaj <--> Iran                     |
  +----------------------------------------------------------+

  MARHALE 01/07  [#------]  Entekhab-e noe server
  ----------------------------------------------------------
  Aval Server Kharaj ra nasb konid, sepas Server Iran.

  1: Server Kharaj  (pishnahadi baraye shoroo)
  2: Server Iran
  0: Khorooj

  > Entekhab:
```

Terminal dar halat-e TTY rangbandi darad. Har marhale tozih, progress va natije-ye khodash ra neshan midahad. Baraye terminal-e bedoon rang, `NO_COLOR=1` ghabel-e estefade ast.

## Marhale-haye nasb

| Marhale | Che kari anjam mishavad? | Meghdar-e mesal |
|:---:|---|---|
| 01 | Entekhab-e noe server | `1` Kharaj / `2` Iran |
| 02 | IP public-e hamin server va peer | IP-haye vagheyi VPS |
| 03 | MTU tunnel | `1400` (pishfarz) |
| 04 | Port-haye TCP inbound | `443,8443` |
| 05 | Port-haye UDP inbound | Khali agar niaz nist |
| 06 | Address-dehi tunnel / mohafezat-e SSH | `22` ya port-e vagheyi SSH dar Iran |
| 07 | Kholase va taeed-e tanzimat | `YES` |

Pas az taeed, installer 4 marhale-ye ejra ra namayesh midahad:

| 01 | 02 | 03 | 04 |
|---|---|---|---|
| Zakhire config | Faal-sazi GRE va firewall | Barresi service va interface | Natije-ye nasb |

- Pish az `YES`, config va network dastkari nemishavand.
- Hadaghal yek port TCP ya UDP lazem ast; hadaksar 15 port dar har list.
- Faghat port-haye vagheyi Xray/V2Ray ra vared konid. Port-haye tekrar shode ya namotabar rad mishavand.
- TCP/UDP port-ha va MTU dar har do server yeksan bashand.
- Port-e SSH Server Iran nabayad dar TCP forwarding bashad. Agar `SSH_CONNECTION` dar environment mojood bashad, port-e faal ham check mishavad.

## Pishniaz-ha

| Mored | Niaz |
|---|---|
| OS | Ubuntu 22.04 / 24.04 |
| Dastresi | root ya sudo dar har do server |
| Network | IPv4 public-e mostaghim, routing-e sahih, GRE-capable provider |
| Tools | `iproute2`, `iptables`, `python3`, `systemd`, `curl`, `util-linux` |
| Firewall | IP protocol **47 (GRE)** beyn-e IP public-e har do server |

Agar abzarha nasb nistand:

```bash
sudo apt-get update && sudo apt-get install -y iproute2 iptables python3 curl util-linux
```

> [!NOTE]
> GRE **IP protocol 47** ast, na TCP/UDP port 47. GRE be tanhayi encryption ya authentication nemidahad. Mojaz boodan-e GRE dar firewall-e provider va host ra check konid. VPS-e posht-e NAT niyaz be tanzimat-e ezafi darad.

## Shekl-e network

```text
  Client
    |
    | TCP/UDP inbound ports
    v
  Server Iran                         Server Kharaj
  Public IP Iran                      Public IP Kharaj
  10.200.0.2/30 <===== GRE ========> 10.200.0.1/30
      DNAT + SNAT                          Xray
                                           |
                                           v
                                        Internet
```

- Server Iran port-haye entekhab shode ra be GRE endpoint-e Kharaj forward mikonad.
- Return traffic-e haman connection az GRE bazmigardad.
- Xray dar Server Kharaj bayad rooye IP tunnel ya hame-ye interface-ha listen konad.
- Outbound traffic-e Xray az route-e mamooli Server Kharaj estefade mikonad.
- In script Xray ra nasb nemikonad, full-tunnel/TUN nist va default route ya policy route ra avaz nemikonad.

## Modiriat

Pas az nasb, dastoor-e `gre-2027` dar server dar dastres ast:

| Dastoor | Amalkard |
|---|---|
| `sudo gre-2027 --status` | Vaziyat-e service, tunnel va port-ha |
| `sudo gre-2027 --remove` | Hazf ba taeed-e `DELETE` |
| `sudo gre-2027 --help` | Rahnamaye dastoorha |
| `sudo gre-2027` | Namayesh-e menu |

Installer baraye hefz-e config-e ghabli, nasb rooye nasb-e mojood ra rad mikonad. Baraye taghir-e version ya role, aval config ra zakhire konid, nasb-e ghabli ra ba dastoor-e khodash hazf konid va sepas nasb-e jadid ra anjam dahid. In kar ghat-e movaghat dar tunnel darad.

## Network safety

- Forwarding faghat baraye port-haye entekhab shode; DNAT-e koli ya firewall flush anjam nemishavad.
- Rule-e GRE ba IP public-e peer mahdood mishavad; rule-haye digar-e host tavasot in installer pak nemishavand.
- State dar `/etc/gre-2027/state` ba permission-e `600` zakhire mishavad.
- Service ba systemd pas az reboot dobare start mishavad.
- Dar soorat-e khata dar nasb, installer talash mikonad taghirat-e khodash ra rollback konad; agar kamel nabashad hoshdar midahad.
- Hazf faghat rule-haye sabt shode va interface/service-e hamin project ra darbar migirad. IPv4 forwarding dar Iran be meghdar-e ghabli bargardande mishavad.

> [!WARNING]
> Hifz-e dastresi SSH be port-e vagheyi SSH, firewall va network-e host vabaste ast. Nasb-e local-e movafagh be mani-ye ertebat-e test shode beyn-e do VPS nist. Ghabl az production, har do server va inbound-ha ra test konid.

## Troubleshooting

<details>
<summary><strong>Service ya interface GRE faal nist</strong></summary>

```bash
sudo gre-2027 --status
sudo systemctl status gre-2027.service --no-pager
sudo journalctl -u gre-2027.service -n 50 --no-pager
ip -details link show gre2027
ip -4 addr show dev gre2027
ip -s link show gre2027
```

</details>

<details>
<summary><strong>GRE faal ast vali inbound vasl nemishavad</strong></summary>

```bash
sudo iptables -S
sudo iptables -t nat -S
sysctl net.ipv4.ip_forward
```

IP peer, protocol GRE dar provider, port-ha, MTU va listen-e Xray ra check konid. Vaziyat-e `active` dar systemd faghat nasb-e local ra neshan midahad.

</details>

## Test-ha

```bash
bash -n gre.sh
bash tests/test-gre.sh
```

CI syntax, input validation, SSH exclusion, role mapping, cancellation, firewall rule accounting, rollback va nasb/hazf dar host-e mock ra barresi mikonad. Test-ha network-e vagheyi do VPS ra taghir nemidahand.

Secret, SSH key, password ya config-e khosoosi ra dar repository-e public commit nakonid.

---

<div align="center">

**GRE 2027** · [Changelog](CHANGELOG.md) · [GitHub Actions](https://github.com/Mahdibr77/GRE-2027/actions)

</div>
