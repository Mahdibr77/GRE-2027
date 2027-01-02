# GRE 2027 - Changelog

## 2027.01.02.3 - Offline release and tunnel status
- Release package with a standalone script, bilingual guides and SHA-256 checksums.
- Offline install and binary-only offline update without requiring curl.
- Read-only status with local configuration, service, boot persistence, counters and five-packet peer test.
- Distinguish connected, degraded and unconfirmed ICMP; do not treat an UP interface as proof of connectivity.
- Installed online update uses the latest published Release asset.
- Release workflow runs safety and mocked behavior tests before publishing.

## 2027.01.02.2
- Read update metadata without executing the downloaded script before confirmation.
- Match the GRE type and both endpoints before changing or deleting an existing interface.
- Bind Iran TCP checks to gre2027 and label foreign service checks as local.
- Use Server Kharej consistently in the menu and both guides.

## 2027.01.02.1 - Update, check va repair
- Update-e atomic file-e ejra ba hefz-e config va tunnel; backup va rollback-e version-e ghabli.
- Health check-e service, WAN, GRE endpoint, route, firewall, ICMP va TCP.
- Repair-e config ba taeed REPAIR, bedoon flush firewall.
- Barresi-e IP public-e local, tadakhol-e subnet va SSH daemon/listener ports.
- Hazf-e rule-haye tekrari az ledger va bazgardani dar khata-ye sabt rule.
- README FA/EN: dastoorhaye yek-khati nasb, update va hazf.
- Mock tests baraye update, rollback, khata-ye download, check va repair.

## Installer refresh va bug fix
- Menu: 1 Server Kharaj, 2 Server Iran, 0 Khorooj. Role-haye config-e ghabli taghir nakardand.
- Banner-e morattab, progress-e 7 marhale, kholase va 4 marhale-ye ejra.
- Canonical decimal port/MTU; jologiri az zero-padding bypass, overflow va port-e tekrari.
- Barresi start-e service va interface; rollback dar khata-ye nasb va jologiri az nasb-e hamzaman.
- Sabt-e yekbare rule-ha, hazf-e mahdood va SNAT faghat baraye connection-haye DNAT.
- README baztarahi shod; CI revision-e khodash ra test mikonad.
- Test-e mock baraye har do role, laghv, EOF, SSH conflict, install/remove va rollback.

## Installer UI va rahnamaye nasb
- Tamam-e prompt-ha va payam-haye terminal be Finglish tabdil shodand.
- Banner-e terminal va status-haye INFO, MOVAFAGH, HOSHDAR va KHATA yekdast shodand.
- Installer-e 7 marhale-i ba tozih ghabl az har voroodi ezafe shod.
- Kholase-ye tanzimat ghabl az ejraye taghirat namayesh dade mishavad.
- Taied-e sarihe YES ghabl az taghir-e network va firewall ezafe shod.
- README be Finglish baznevisi shod va nasb ba yek dastoor ra tozih midahad.

## Network safety
- SSH az list-e TCP forwarding dar Server Iran mostasna ast.
- Faghat port-haye entekhab shode forward mishavand; DNAT-e koli vojood nadarad.
- Default Route va Policy Route taghir nemikonand.
- GRE faghat az IP public-e peer-e tarif shode ghabool mishavad.
- Faghat ghavanin-e firewall-e sabt shode tavasot GRE 2027 hazf mishavand.
- Meghdar-e ghabli IPv4 forwarding dar Server Iran be vaqt-e hazf bazgardani mishavad.

## Validation
- Bash syntax check: MOVAFAGH
- GRE static safety tests: MOVAFAGH
- Finglish-only terminal check: MOVAFAGH
- GitHub Actions on main: MOVAFAGH

Test-e end-to-end rooye har do VPS ghabl az estefade-ye production lazem ast.
