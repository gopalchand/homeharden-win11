# README FIRST:  CIS-Based Windows 11 Home Hardening with Wazuh SCA
*** USE AT YOUR OWN RISK - THIS IS NOT AN OFFICIAL CIS PRODUCT ***

Registry and PowerShell hardening for **Windows 11 Home (standalone)**, scored by a custom
Wazuh SCA policy (`windows-home-11.yml`). Windows 11 Home has no Group Policy
editor, so every setting is applied through `.reg` files and PowerShell instead.

See [policy/README.md](../policy/README.md) for how to obtain and generate the
`windows-home-11.yml` policy. The file is built locally from the copy that ships with Wazuh,
rather than downloaded, because it is derived from CIS Benchmark content.
Note that this is a personal Home-edition baseline, not an official CIS product.

## Results

| Stage | Passed | Failed | Score |
|-------|--------|--------|-------|
| Original scan (Enterprise CIS policy) | 128 | 346 | 27%|
| Home-specific SCA policy | 124 | 315 | 28% |
| After parts 1-3 and both scripts | 213 | 226 | 48% |
| After part 4 | 389 | 50 | 88% |

43 checks are not applicable (up from 8 in the original scan). Scan date: Dec 12, 2026.

## The kit

| File | Purpose |
|------|---------|
| `cis-windows11-home.reg` | Part 1: firewall, UAC, Defender, SMB signing, AutoPlay, SmartScreen, LSA |
| `cis-windows11-home-part2.reg` | Part 2: privacy settings, machine-wide screen lock |
| `cis-windows11-home-part3.reg` | Part 3: LSA/NTLM, TCP/IP, Winlogon, event logs |
| `cis-windows11-home-part4.reg` | Part 4: corrected registry paths for the remaining failed checks |
| `cis-windows11-home-part4-optional.reg` | Part 4 settings that change behaviour (printing, RDP, camera, sleep) |
| `finish-hardening.ps1` | Password policy, SMBv1 removal, Guest account |
| `services-audit.ps1` | Disables CIS-flagged services, sets audit policy |
| `part4-extras.ps1` | Defender real-time protection check, optional account renames |
| `backup-before-part3.ps1` | Exports keys, service start types and audit policy |
| `rollback-*.reg` / `rollback-*.ps1` | One rollback per apply stage |

## Apply order

1. Create a System Restore point and run the backup script.
2. Import the part 1, 2, 3 and 4 `.reg` files in order.
3. Run `finish-hardening.ps1`, `services-audit.ps1` and `part4-extras.ps1`.
4. `gpupdate /force`, reboot, then restart the Wazuh agent (`Restart-Service WazuhSvc`) to re-scan.

If you want the optional settings, import `cis-windows11-home-part4-optional.reg` **after** the main
part 4 file. Both write the Kerberos `SupportedEncryptionTypes` value and the last import wins, so
the other order quietly restores RC4.

Before rebooting, check that you can still sign in and elevate. The commands are in section 1 of
the [Part 3 and Part 4 guide](part4-guide.md).

## Lessons learned

- **SCA checks read specific registry paths.** Part 3 wrote some values to the wrong place,
  so they never counted. Part 4 was generated directly from the failed-check list, using the
  exact path and value each check reads. That single step moved the score from 48% to 88%.
- **A value can break a check.** Setting `SpynetReporting` made check 18.10.42.5.2 fail,
  because the check passes only when the value is absent.
- **`.reg` import needs the header on line one.** Comments above
  `Windows Registry Editor Version 5.00` cause "you can only import binary registry files".
- **Standalone PCs can't pass domain checks.** The domain-member checks (2.3.6.x, 18.6.14.1)
  don't apply on a standalone machine.

## Settings that can bite

| Setting | Effect |
|---------|--------|
| `NoConnectedUser=3` | Blocks Microsoft account sign-in. Check with `Get-LocalUser \| Select Name, PrincipalSource` first. |
| `ConsentPromptBehaviorUser=0` (optional file) | Standard users cannot elevate at all; relies on Secondary Logon (`seclogon`) staying enabled |
| `DisableFileSyncNGSC=1` | Turns off OneDrive file sync |
| `LmCompatibilityLevel=5` | Older NAS drives and printers may fail to connect |
| `DisableDomainCreds=1` | Windows stops saving network passwords |
| SMBv1 removal | Breaks very old printers and scanners |
| Spooler, RDP, Server disabled (optional file) | No printing, incoming RDP or file sharing |
| Camera disabled (optional file) | Webcams stop working in apps |
| Feature updates deferred 180 days (optional file) | Major Windows updates delayed |
| Kerberos RC4 dropped (optional file) | Sets `SupportedEncryptionTypes` to `0x7ffffff8`. RC4-only NAS boxes, printers and Kerberos appliances stop authenticating |
| Password policy (length 14, history 24, lockout 5) | Affects every user at next sign-in |

## What still fails (50 checks)

These are left out on purpose:

| Group | Checks |
|-------|--------|
| BitLocker policies | 18 |
| LAPS (needs Active Directory or Entra) | 7 |
| Domain-member checks | 7 |
| Virtualization-based security | 6 |
| Microsoft Store removal | 4 |
| Services not installed | 2 |
| IPv6 disable, Thunderbolt block, block Microsoft accounts | 3 |
| Unresolved (account rename, news/widgets) | 3 |

## Rolling back

Every apply file has a matching rollback. Rollback files delete the values the stage added; they
do not restore whatever was there before. For exact prior state, import the `reg export` backups
in `C:\backup\`. On a physical PC the safety net is a System Restore point plus those backups and
a service-startup CSV, not a VM snapshot. Test on one machine before applying elsewhere.

## Caveats

Test on a pilot machine first. Hardening can break legacy devices and workflows, and the
optional file in particular changes how the PC behaves. This is a personal Home-edition
baseline, not an official CIS product.

## Acknowledgements

Parts of this project (registry files, PowerShell scripts and documentation) were drafted with
the help of [Perplexity](https://www.perplexity.ai/), an AI assistant. All settings were
reviewed and tested by the author on a Windows 11 Home PC. Use at your own risk.
