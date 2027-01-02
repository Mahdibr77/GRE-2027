<div align="center">

# GRE 2027

**GRE Tunnel Manager · Server Kharej ↔ Server Iran**

One-command installation · Guided Finglish installer · Port-scoped forwarding

**Documentation language / زبان مستندات**

[![فارسی](https://img.shields.io/badge/فارسی-مطالعه-334155?style=for-the-badge)](README.md)
[![English](https://img.shields.io/badge/English-Active-0891B2?style=for-the-badge)](README.en.md)

[فارسی](README.md) | **English**

[![CI tests](https://github.com/Mahdibr77/GRE-2027/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/Mahdibr77/GRE-2027/actions/workflows/test.yml)
![Ubuntu 22.04 / 24.04](https://img.shields.io/badge/Ubuntu-22.04%20%7C%2024.04-E95420?logo=ubuntu&logoColor=white)
![Bash](https://img.shields.io/badge/Bash-Installer-4EAA25?logo=gnubash&logoColor=white)
![GRE](https://img.shields.io/badge/GRE-IP%20Protocol%2047-0E7490)

[Quick start](#quick-start) · [Update & removal](#update-and-removal) · [Installation steps](#installation-steps) · [Management](#management) · [Troubleshooting](#troubleshooting)

</div>

---


## Offline installation and tunnel status

Download `gre.sh` and `SHA256SUMS` from the [Releases page](https://github.com/Mahdibr77/GRE-2027/releases/latest) on a connected device. `GRE-2027-offline.tar.gz` also contains the script and both guides. Keep the release files together for checksum verification (download the archive too to verify all entries). Transfer them to the servers with SCP/SFTP or the provider console.

Run the reviewed local file without GitHub, curl or apt access. Preinstalled prerequisites: Bash, iproute2, iptables, procps, Python 3, systemd, util-linux and standard system utilities; iputils-ping is needed for the ping probe. If tools are missing, transfer packages and dependencies matching the Ubuntu version and architecture separately.

Install on Kharej first, then Iran (menu options 1 and 2). The independent examples below cover installation, status, full check, local update and removal. **Only run removal when you intend to delete the tunnel.**

```bash
sha256sum --ignore-missing -c SHA256SUMS
sudo bash gre.sh --install
```

```bash
sudo gre-2027 --status
sudo gre-2027 --check
```

```bash
sudo bash gre.sh --update
```

```bash
sudo gre-2027 --remove
```


Status reports service state, reboot persistence, addresses, MTU, interface counters and a five-packet GRE peer probe. CONNECTED means five replies and zero loss, DEGRADED means packet loss, and NOT CONFIRMED may mean ICMP filtering or an unreachable peer. These checks do not replace TCP/UDP application tests.

If using the old `vatan-m2` script, inspect legacy rules using the recovery console before migrating; do not run both tunnel managers alongside each other. Offline installation does not eliminate the transport requirement: IP protocol 47 must still pass between peers.

## Quick start

Run this command on **Server Kharej (foreign server)** first, then on **Server Iran**. It downloads the installer from `main` and deletes the temporary file when execution finishes.

```bash
sudo bash -c 'set -Eeuo pipefail; f="$(mktemp)"; trap '\''rm -f "$f"'\'' EXIT; curl -fsSL https://raw.githubusercontent.com/Mahdibr77/GRE-2027/main/gre.sh -o "$f"; chmod 700 "$f"; "$f" --install'
```

> [!IMPORTANT]
> Review the public script before running it as root. Keep the VPS provider's recovery console available. The installer does not install packages or change the default route.

| 1. Server Kharej | 2. Server Iran |
|---|---|
| Select `1: Server Kharej`. | Select `2: Server Iran`. |
| Enter the foreign public IP, then the Iranian public IP. | Enter the Iranian public IP, then the foreign public IP. |
| Enter the Xray inbound ports. | Enter the same ports and MTU. |
| Review the summary and enter `YES`. | Specify the actual SSH port and enter `YES`. |

## Update and removal

### One-command update

Run the following on the existing server and confirm with `UPDATE`. This also works when the installed version does not yet support the update command.

```bash
sudo bash -c 'set -Eeuo pipefail; f="$(mktemp)"; trap '\''rm -f "$f"'\'' EXIT; curl -fsSL https://raw.githubusercontent.com/Mahdibr77/GRE-2027/main/gre.sh -o "$f"; chmod 700 "$f"; "$f" --update'
```

The update atomically replaces the executable without deleting the tunnel, changing the existing IPs/ports, or restarting the service. A previous executable is retained at `/etc/gre-2027/previous.sh`. Network reapplication changes take effect the next time the service starts or after an optional `--repair`, which may briefly disrupt connections.

### One-command removal

Run the following on the target server and confirm with `DELETE`. Removal stops its tunnel and removes the installation and local previous-executable backup.

```bash
sudo bash -c 'set -Eeuo pipefail; f="$(mktemp)"; trap '\''rm -f "$f"'\'' EXIT; curl -fsSL https://raw.githubusercontent.com/Mahdibr77/GRE-2027/main/gre.sh -o "$f"; chmod 700 "$f"; "$f" --remove'
```

## Terminal preview

The installer uses **Finglish (Persian written in Latin characters)**. Each stage displays guidance, a progress indicator and its result. Interactive terminals support color; set `NO_COLOR=1` to disable it.

```text
  +----------------------------------------------------------+
  |  G R E   /   2 0 2 7                                     |
  |  Tunnel Manager  |  Kharej <--> Iran                     |
  |  Version: 2027.01.02.2                                   |
  +----------------------------------------------------------+

  MARHALE 01/07  [#------]  Entekhab-e noe server
  ----------------------------------------------------------
  Aval Server Kharej ra nasb konid, sepas Server Iran.

  1: Server Kharej  (pishnahadi baraye shoroo)
  2: Server Iran
  0: Khorooj

  > Entekhab:
```

## Installation steps

| Stage | Operation | Example |
|:---:|---|---|
| 01 | Choose server role | `1` foreign / `2` Iran |
| 02 | Enter local and peer public IPs | Actual VPS IPv4 addresses |
| 03 | Set the tunnel MTU | `1400` (default) |
| 04 | Enter TCP inbound ports | `443,8443` |
| 05 | Enter UDP inbound ports | Leave empty if not needed |
| 06 | Tunnel addressing or SSH protection | `22` or actual Iran SSH port |
| 07 | Review and confirm settings | `YES` |

After confirmation, four execution stages are displayed:

| 01 | 02 | 03 | 04 |
|---|---|---|---|
| Save configuration | Activate GRE and firewall | Check service and interface | Show installation result |

- Network and installation configuration are not changed before the `YES` confirmation.
- At least one TCP or UDP port is required; each list accepts up to 15 ports.
- Enter only actual Xray/V2Ray inbound ports. Duplicate and invalid ports are rejected.
- Match the port lists and MTU on both servers.
- The Iran server's SSH port must not be included in TCP forwarding. The active SSH port is also checked when `SSH_CONNECTION` is available. Detectable SSH daemon and listening socket ports are checked too.

## Prerequisites

| Item | Requirement |
|---|---|
| OS | Ubuntu 22.04 / 24.04 |
| Access | Root or sudo on both servers |
| Network | Direct public IPv4, valid routing and a GRE-capable provider |
| Tools | `iproute2`, `iptables`, `python3`, `systemd`, `curl`, `util-linux` |
| Firewall | Allow IP protocol **47 (GRE)** between the two public IPs |

If the required tools are missing:

```bash
sudo apt-get update && sudo apt-get install -y iproute2 iptables python3 curl util-linux iputils-ping
```

> [!NOTE]
> GRE is **IP protocol 47**, not TCP/UDP port 47. GRE itself provides neither encryption nor authentication. Check both the host and provider firewalls. A VPS behind NAT requires additional configuration.

## Network architecture

```text
  Client
    |
    | TCP/UDP inbound ports
    v
  Server Iran                         Server Kharej
  Public IP Iran                      Public IP Kharej
  10.200.0.2/30 <===== GRE ========> 10.200.0.1/30
      DNAT + SNAT                          Xray
                                           |
                                           v
                                        Internet
```

| Server | Tunnel address | Function |
|---|---|---|
| Foreign | `10.200.0.1/30` | Receives Xray connections |
| Iran | `10.200.0.2/30` | Forwards selected inbound ports |

- The Iran server forwards connections on selected inbound ports to the foreign GRE endpoint.
- Return traffic for those connections travels back over GRE.
- Xray on the foreign server must listen on the tunnel IP or all interfaces.
- Xray's outbound traffic uses the foreign server's ordinary route.
- This project does not install Xray, configure a full tunnel or TUN, or modify default or policy routes.

## Management

Once installed, use the `gre-2027` command to manage the tunnel.

| Command | Purpose |
|---|---|
| `sudo gre-2027 --status` | Show service, tunnel and port status |
| `sudo gre-2027 --check` | Check firewall, routes, peer and TCP ports |
| `sudo gre-2027 --repair` | Reapply configuration with `REPAIR` confirmation |
| `sudo gre-2027 --update` | Update the executable, preserve live tunnel; confirm `UPDATE` |
| `sudo gre-2027 --rollback` | Restore the previous executable; confirm `ROLLBACK` |
| `sudo gre-2027 --version` | Show installed version |
| `sudo gre-2027` | Open the management menu |
| `sudo gre-2027 --help` | Display command help |
| `sudo gre-2027 --remove` | Remove with `DELETE` confirmation |

The installer refuses to overwrite an existing installation. To change roles, IPs or port lists, back up your configuration, remove the old installation using its own command and reinstall, allowing for a temporary tunnel interruption. Software updates do not require removal.

### Health check

After installing or updating, run on both servers:

```bash
sudo gre-2027 --check
```

The diagnostic is read-only: it checks service and boot activation, GRE addressing, WAN and peer routes, firewall rules, Iran IPv4 forwarding, peer ICMP and TCP ports. Iran probes the foreign tunnel endpoint; the foreign host probes its local tunnel address.

Iran binds TCP probes to `gre2027`. Exit code `2` with `peer az tarighe gre2027` means the TCP connection succeeded over GRE despite unconfirmed ping. On the foreign host, `service local` only confirms local reachability.

| Exit code | Meaning |
|---|---|
| `0` | Completed checks passed |
| `1` | Local issue or TCP service unreachable |
| `2` | Local checks passed; ICMP response unconfirmed |

No ping reply does not necessarily mean GRE is down. Ping requires `iputils-ping`. UDP and actual client-to-Iran-public-IP ingress must be tested independently.

## Safety and configuration protection

- Only selected ports are forwarded. No catch-all DNAT or firewall flushing is performed.
- The GRE allow rule is scoped to the peer's public IP, and unrelated host firewall rules are not deleted.
- Configuration is stored in `/etc/gre-2027/state` with permissions `600`.
- The service starts automatically after reboot using systemd.
- On installation failure, the installer attempts to roll back its own changes and warns if rollback is incomplete.
- Removal targets the project's recorded rules and its associated interface and service. The previous IPv4 forwarding value is restored on Iran.

> [!WARNING]
> Preserving SSH access depends on the actual SSH port, firewall and host network. A successful local installation does not prove connectivity between the two servers. Test both VPS endpoints and their inbound ports before production use.

## Troubleshooting

<details>
<summary>GRE service or interface is inactive</summary>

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
<summary>GRE is active, but Xray inbound connections fail</summary>

```bash
sudo iptables -S
sudo iptables -t nat -S
sysctl net.ipv4.ip_forward
```

Check the peer IP, provider GRE permissions, port lists, MTU and Xray's listening addresses. An `active` systemd status only indicates local activation.

</details>

## Testing

```bash
bash -n gre.sh
bash tests/test-gre.sh
```

CI covers Bash syntax, input and route conflict validation, SSH port exclusion, role selection, cancellation, firewall rule accounting, simulated install/remove, update, version rollback, diagnostic and repair. Tests do not modify the actual network of two VPS endpoints.

Do not commit passwords, SSH keys, or other secrets to this public repository.

---

<div align="center">

**GRE 2027** · [فارسی](README.md) · [Changelog](CHANGELOG.md) · [GitHub Actions](https://github.com/Mahdibr77/GRE-2027/actions)

</div>
