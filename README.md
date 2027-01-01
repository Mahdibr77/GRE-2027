# GRE 2027
## Secure GRE Tunnel Manager

GRE 2027 baraye ijad-e yek GRE tunnel beyn-e do Linux server tarahi shode ast. In version faghat port-haye entekhab shode V2Ray/Xray inbound ra forward mikonad va SSH va Default Route ra dast-nazade negah midarad.

### Vizhegi-ha
- Installer-e rahnamayi shode ba prompt-haye Finglish
- Banner-e terminal, rangbandi va status-haye INFO / MOVAFAGH / HOSHDAR / KHATA
- 7 marhale ba tozih ghabl az har voroodi
- Namayesh-e kholase-ye kamel ghabl az ejraye taghirat
- Forward faghat baraye TCP/UDP port-haye entekhab shode
- Jologiri az forward shodan-e port-e SSH dar Server Iran
- Bedoon-e taghir-e Default Route va Policy Route
- Mahdood kardan-e GRE bar asas IP public-e server-e moghabel
- Hazf-e hadafmand-e faghat ghavanin-e firewall-e sabt shode tavasot GRE 2027
- Ejraye khodkar ba systemd pas az reboot
- Bazgardani-e meghdar-e ghabli IPv4 forwarding dar zaman-e hazf

### Pishniaz-ha
- Ubuntu 22.04 ya 24.04
- Dastresi root rooye har do server
- Abzarhaye `iproute2`, `iptables`, `python3`, `systemd`, `curl`
- IP public-e IPv4 baraye har do server
- Firewall-e provider bayad **IP protocol 47 (GRE)** ra beyn-e do IP public mojaz konad

> GRE yek IP protocol ba shomare 47 ast; TCP port 47 ya UDP port 47 nist. Dar panel-e provider bayad khod-e protocol GRE ra allow konid.

### Nasb ba yek dastoor

In dastoor ra rooye har server ejra konid. Script ra az branch-e `main` download mikonad, installer-e rahnamayi shode ra ejra mikonad va dar payan file-e movaghat ra pak mikonad:

~~~bash
sudo bash -c 'set -Eeuo pipefail; f="$(mktemp)"; trap '\''rm -f "$f"'\'' EXIT; curl -fsSL https://raw.githubusercontent.com/Mahdibr77/GRE-2027/main/gre.sh -o "$f"; chmod 700 "$f"; "$f" --install'
~~~

**Tartib-e pishnahadi:**
1. Aval rooye **Server Kharaj** ejra konid va role `2` ra entekhab konid.
2. Sepas rooye **Server Iran** ejra konid va role `1` ra entekhab konid.
3. IP public, list-e port-ha va MTU bayad beyn-e har do server motabegh bashad.

### Marhale-haye installer

| Marhale | Voroodi | Che meghdari vared konim? |
|---|---|---|
| 1 | Server role | `1` baraye Server Iran, `2` baraye Server Kharaj |
| 2 | Public IP | Aval IP public-e hamin server, sepas IP public-e server-e moghabel |
| 3 | MTU | Meghdar-e pishfarz `1400` ra negah darid, magar inke dalil-e test shode baraye taghir dashte bashid |
| 4 | TCP ports | Faghat TCP inbound port-haye Xray, mesle `443,8443` |
| 5 | UDP ports | Ekhtiari; agar inbound-e Xray UDP niaz nadarad khali bezarid |
| 6 | SSH / Tunnel IP | Dar Server Iran port-e vagheyi SSH ra vared konid; dar Server Kharaj address-e tunnel namayesh dade mishavad |
| 7 | Review | Kholase ra check konid va baraye ejra `YES` vared konid |

### Rahnamaye port-ha

- List-e TCP/UDP V2Ray bayad rooye har do server yeksan vared shavad.
- Faghat port-hayi ra vared konid ke vaghean dar Xray Server Kharaj be onvan-e inbound tarif shode-and.
- Port-e SSH ra be list-e TCP ezafe nakonid. Installer-e Server Iran in ta'aroz ra rad mikonad.
- UDP ra faghat vaghti vared konid ke inbound-e Xray be UDP niaz dashte bashad.
- Hadaksar 15 port dar har list ghabool mishavad.

Mesal:
~~~text
TCP ports: 443,8443
UDP ports: (agar niaz nist khali)
SSH port on Server Iran: 22
~~~

### GRE tunnel address-ha

| Server | GRE address |
|---|---|
| Server Kharaj | `10.200.0.1/30` |
| Server Iran | `10.200.0.2/30` |

### Dastoorhaye modiriat

Agar file-e `gre.sh` rooye server mojood ast:

~~~bash
sudo bash gre.sh --status
sudo bash gre.sh --remove
sudo bash gre.sh --help
~~~

Baraye hazf, kalame-ye `DELETE` darkhast mishavad. Faghat ghavanin-e sabt shode tavasot GRE 2027 hazf mishavand. Tunnel va service-e marboot hazf mishavand va IPv4 forwarding dar Server Iran be meghdar-e ghabli bazmigardad.

### Esteghlal-e SSH va routing

- Hich DNAT baraye SSH sakhte nemishavad.
- Faghat port-haye TCP/UDP entekhab shode forward mishavand.
- Port-e SSH dar Server Iran ba list-e TCP moghayese mishavad va dar soorat-e ta'aroz nasb rad mishavad.
- Default Route va Policy Route taghir nemikonand.
- Firewall chain-ha flush nemishavand va ghavanin-e gheiremarboot hazf nemishavand.
- GRE faghat az IP public-e peer-e tarif shode ghabool mishavad.

In design khatar-e ghat shodan-e SSH be dalil-e DNAT-e koli ya taghir-e route ra kam mikonad. Ba in hal, voroodi-e eshtebah-e IP/port, firewall-e provider, ghavanin-e gheiremarboot-e host ya outage-e shabake hanooz mitavanad dastresi ra mokhtal konad. Ghabl az taghirat-e remote, console-e emergency VPS ra dar dastres dashte bashid.

### Raftar-e network

- Server Iran faghat port-haye entekhab shode ra be GRE endpoint-e Server Kharaj DNAT mikonad.
- Return traffic az masir-e GRE bazmigardad.
- Server Kharaj faghat port-haye entekhab shode az peer-e GRE ra allow mikonad.
- Outbound traffic-e Xray rooye Server Kharaj az routing-e mamooli-e hamin server estefade mikonad.
- In design inbound-haye V2Ray/Xray ra forward mikonad; tamami traffic-e operating system ra az GRE rad nemikonad va TUN/transparent proxy ra tanzim nemikonad.

### Troubleshooting

~~~bash
ip -details link show gre2027
ip -4 addr show dev gre2027
ip -s link show gre2027
ip route get PEER_PUBLIC_IP
systemctl status gre-2027.service --no-pager
iptables -S
iptables -t nat -S
sysctl net.ipv4.ip_forward
~~~

Firewall-e provider va mojaz boodan-e IP protocol 47 dar har do jahate ersal ra ham check konid.

### Test-ha

~~~bash
bash -n gre.sh
bash tests/test-gre.sh
~~~

GitHub Actions baraye push va pull request test-e syntax va static safety ra ejra mikonad. In test-ha jaygozin-e test-e vagheyi beyn-e har do VPS nistand.

### Security

Password, private SSH key, etela'at-e panel ya secret-haye digar ra dar repository-e public commit nakonid. Baraye baznashr-e code, license-e monaseb ezafe konid.
