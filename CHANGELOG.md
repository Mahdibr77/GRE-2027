# GRE 2027 - Changelog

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
