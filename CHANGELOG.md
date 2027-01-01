# GRE 2027 - Changelog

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
