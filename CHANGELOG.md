# GRE 2027 - Changelog

## Installer UI and guided setup
- Replaced Persian-script terminal messages with Finglish and clear English technical labels.
- Added a professional ASCII terminal banner and consistent INFO, OK, WARN and ERROR states.
- Added a 7-step guided installation flow with an explanation before each input.
- Added a pre-install summary showing role, public IPs, WAN interface, GRE address, ports, SSH port and MTU.
- Added explicit YES confirmation before applying network and firewall changes.
- Added clear progress messages during configuration, service creation and tunnel activation.
- Rewrote README in Finglish with a one-command installer and a step-by-step explanation.

## Network safety
- Keeps SSH outside the forwarded TCP port list.
- Uses selected TCP/UDP ports only; no catch-all DNAT.
- Does not change the default route or add policy routes.
- Restricts GRE input to the configured peer public IP.
- Removes only firewall rules recorded by GRE 2027.
- Restores the previous IPv4 forwarding value on Server Iran during removal.

## Validation
- Bash syntax check passed.
- GRE static safety tests passed.
- Finglish-only terminal output check passed.
- GitHub Actions completed successfully on main.

End-to-end testing on both production VPS instances is still required before deployment.