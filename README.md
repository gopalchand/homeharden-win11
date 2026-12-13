# homeharden-win11

Registry and PowerShell hardening for **Windows 11 Home (standalone)**, scored with a custom
Wazuh SCA policy (`windows-home-11.yml`, policy ID `win11_home`). Windows 11 Home has no Group
Policy editor, so every setting is applied through `.reg` files and PowerShell instead.

> Based on the CIS Benchmarks. This is a personal baseline, not an official CIS product, and is
> not affiliated with or endorsed by CIS or Wazuh.

## Results

| Stage | Passed | Failed | Score |
|-------|--------|--------|-------|
| Home-specific SCA policy | - | 315 | - |
| After parts 1-3 and both scripts | 213 | 226 | 48% |
| After part 4 | 389 | 50 | 88% |

43 checks are not applicable. Scan date: 12 Dec 2026.

## Repository layout

| Directory | Contents |
|-----------|----------|
| `reg/` | Registry files for parts 1 to 4 (to be added) |
| `scripts/` | PowerShell scripts: hardening, services, audit policy, backup (to be added) |
| `rollback/` | One rollback file per apply stage (to be added) |
| `policy/` | The Wazuh SCA policy, under its own GPL-2.0 licence (to be added) |
| `docs/` | Guides and notes (to be added) |

## Suggested order

1. Create a System Restore point and run the backup script.
2. Import parts 1 to 4 in order.
3. Run `finish-hardening.ps1`, `services-audit.ps1` and `part4-extras.ps1`.
4. Reboot, then restart the Wazuh agent to re-scan.
5. Check that you can still sign in and elevate before you rely on the changes.

## Lessons learned

- **SCA checks read specific registry paths.** Values written to the wrong place never count.
  Generating part 4 from the failed-check list took the score from 48% to 88%.
- **A value can break a check.** Setting `SpynetReporting` makes check 18.10.42.5.2 fail,
  because that check passes only when the value is absent.
- **`.reg` import needs the header on line one.** Comments above
  `Windows Registry Editor Version 5.00` cause an import error.
- **Standalone PCs cannot pass domain checks.** The domain-member and LAPS checks do not apply.

## Settings that can bite

| Setting | Effect |
|---------|--------|
| `NoConnectedUser=3` | Blocks Microsoft account sign-in |
| `ConsentPromptBehaviorUser=0` | Standard users cannot elevate at all |
| `DisableFileSyncNGSC=1` | Turns off OneDrive file sync |
| `LmCompatibilityLevel=5` | Older NAS drives and printers may fail to connect |
| `DisableDomainCreds=1` | Windows stops saving network passwords |
| SMBv1 removal | Breaks very old printers and scanners |
| Password policy | Affects every user at next sign-in |

## What still fails (50 checks)

Left out on purpose: BitLocker policies (18), LAPS (7), domain-member checks (7),
virtualization-based security (6), Microsoft Store removal (4), services not installed (2),
and three others (IPv6, Thunderbolt block, Microsoft-account block). Three further checks are
unresolved: administrator rename and the news/widgets settings.

## Rolling back

Every apply file has a matching rollback. Rollback files delete values; they do not restore
your previous values. For an exact restore, use the `reg export` backups from the backup script
and a System Restore point.

## Licensing

This repository uses two licences:

- **MIT** (see `LICENSE`) covers the registry files, scripts and documentation written for this
  project.
- **GPL-2.0** covers the Wazuh SCA policy in `policy/`, which has its own `LICENSE` file.

The policy text is derived from CIS Benchmark content. CIS licenses its benchmarks under
Creative Commons Attribution-NonCommercial-ShareAlike, so check the CIS terms before reusing or
redistributing that text.

## Acknowledgements

Parts of this project (registry files, PowerShell scripts and documentation) were drafted with
the help of [Perplexity](https://www.perplexity.ai/), an AI assistant, and reviewed and tested
by the author on a Windows 11 Home PC. A second AI model was used to review the kit.

## Disclaimer

Use at your own risk. Hardening can break legacy devices and lock you out of accounts. Test on
a non-critical machine first and keep a System Restore point.
