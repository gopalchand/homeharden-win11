# homeharden-win11

Registry and PowerShell hardening for **Windows 11 Home (standalone)**, scored with a custom
Wazuh SCA policy (`windows-home-11.yml`). Windows 11 Home has no Group Policy editor, so every
setting is applied through `.reg` files and PowerShell instead.

> Based on the CIS Benchmarks®. This is a personal baseline, not an official CIS product, and is
> not affiliated with or endorsed by CIS or Wazuh.

## Results

| Stage | Passed | Failed | Score\* |
|-------|--------|--------|-------|
| Original scan (Enterprise CIS policy) | 128 | 346 | 27% |
| Home-specific SCA policy | 124 | 315 | 28% |
| After parts 1-3 and both scripts | 213 | 226 | 48% |
| After part 4 | 388 | 51 | 88% |
| With the elevation lockdown imported | 389 | 50 | 88% |

43 checks are not applicable (up from 8 in the original scan). Scan date: 13 Dec 2026.

\* Percentages are measured against revised CIS Benchmarks, scored with the custom Wazuh SCA
policy in this repository rather than the official CIS-CAT tool. A check passes only when the
policy's expected registry path and value are present and correct, so these figures are a
like-for-like comparison between stages here, not a substitute for a CIS-CAT assessment. An
independent assessment will differ, in either direction, depending on how far the policy text
has been revised from the published benchmark.

The last two rows differ by a single check. `ConsentPromptBehaviorUser=0` passes one more check
but leaves a standard user with no way to elevate, which is why it now lives in its own file
(`cis-windows11-home-elevation-lockdown.reg`) rather than in the optional bundle.

## Documentation

Start with the README-first guide, then use the reference and rollback guides as needed.

| Guide | What it covers |
|-------|----------------|
| [README first](docs/README.md) | Results, the kit, apply order, settings that can bite, [admin login troubleshooting](docs/README.md#troubleshooting-signed-in-as-admin-but-not-elevated), what still fails |
| [FAQ](FAQ.md) | Structure, AI-assisted development, what Wazuh is, scoring, safety and licensing questions |
| [Script reference](docs/script-reference.md) | Every file explained setting by setting |
| [Part 3 and Part 4 guide](docs/part4-guide.md) | Part 3 gotchas, the Part 4 add-on, what the optional file changes |
| [Backup and rollback guide](docs/backup-rollback-guide.md) | Restore points, backups, and how to undo each stage |
| [Policy instructions](policy/README.md) | How to obtain the YML and generate the Home policy |

## Repository layout

| Directory | Contents |
|-----------|----------|
| `reg/` | Registry files for parts 1 to 4 |
| `scripts/` | PowerShell scripts: hardening, services, audit policy, backup |
| `rollback/` | One rollback file per apply stage |
| `policy/` | The Wazuh SCA policy instructions, under GPL-2.0 |
| `tools/` | Script to generate the Home policy from the Wazuh copy |
| `docs/` | Guides and notes |

## Suggested order

1. Create a System Restore point and run the backup script.
2. Import parts 1 to 4 in order.
3. Run `finish-hardening.ps1`, `services-audit.ps1` and `part4-extras.ps1`.
4. Reboot, then restart the Wazuh agent to re-scan.
5. Check that you can still sign in and elevate before you rely on the changes.

See the [backup and rollback guide](docs/backup-rollback-guide.md) for the full sequence and the undo
steps for each stage.

## Lessons learned

- **SCA checks read specific registry paths.** Values written to the wrong place never count.
  Generating part 4 from the failed-check list took the score from 48% to 88%.
- **A value can break a check.** Setting `SpynetReporting` makes check 18.10.42.5.2 fail,
  because that check passes only when the value is absent.
- **`.reg` import needs the header on line one.** Comments above
  `Windows Registry Editor Version 5.00` cause an import error.
- **Standalone PCs cannot pass domain checks.** The domain-member and LAPS checks do not apply.
- **An administrator session can still be unelevated.** `whoami` showing the admin account does not
  mean the process holds an elevated token; see the [admin login troubleshooting](docs/README.md#troubleshooting-signed-in-as-admin-but-not-elevated).
- **A stricter UAC value costs one check.** `ConsentPromptBehaviorUser=1` keeps the standard-user
  credential prompt working but fails the check that wants elevation denied. That one check is now
  the entire difference between the optional lockdown file and the default setup.
- **Windows can refuse a policy write.** The widgets values are blocked by `ucpd.sys` on 24H2 and
  later; the import reports access denied, creates nothing, and `reg query` says not found. See the
  two environment-blocked checks below.
- **A check can be a substring search, not a rename test.** The administrator rule runs `net user`
  and fails if any account name contains `Admin` in any of fifteen languages. Renaming the built-in
  account does nothing for it while another account still carries the string.

## Settings that can bite

Rows marked *optional file* only apply if you import `cis-windows11-home-part4-optional.reg`. Read
section 5 of the [Part 4 guide](docs/part4-guide.md) first. Import that file **after** the main
part 4 file, because it overrides one value the main file also writes.

| Setting | Effect |
|---------|--------|
| `NoConnectedUser=3` | Blocks Microsoft account sign-in |
| `ConsentPromptBehaviorUser=0` (*elevation lockdown file*) | Standard users cannot elevate at all; Windows shows "This app has been blocked by your administrator" with no password prompt. In its own file because it removes the ordinary way back in. Undo with `rollback/rollback-elevation-lockdown.reg`; details in [UAC prompt behaviour](docs/README.md#what-the-uac-prompt-settings-actually-do) |
| `DisableFileSyncNGSC=1` | Turns off OneDrive file sync |
| `LmCompatibilityLevel=5` | Older NAS drives and printers may fail to connect |
| `DisableDomainCreds=1` | Windows stops saving network passwords |
| SMBv1 removal | Breaks very old printers and scanners |
| Password policy | Affects every user at next sign-in |
| Camera disabled (*optional file*) | Webcams stop working in apps |
| Print Spooler, Remote Desktop and Server services disabled (*optional file*) | No printing, no incoming RDP, no file sharing |
| Feature updates deferred 180 days (*optional file*) | Major Windows updates delayed |
| Kernel DMA enumeration blocked (*optional file*) | Some external DMA and Thunderbolt devices blocked |
| Defender ASR rules and Network Protection (*optional file*) | Can block legitimate apps or sites; inactive while real-time protection is off |
| Kerberos RC4 dropped (*optional file*) | The optional file sets `0x7FFFFFF8` instead of `0x7FFFFFFC`. Devices that only speak RC4-HMAC — older NAS boxes, some printers and Kerberos appliances — stop authenticating |

## What still fails (51 checks)

Left out on purpose: BitLocker policies (18), LAPS (7), domain-member checks (7),
virtualization-based security (6), Microsoft Store removal (4), services not installed (2),
and three others (IPv6, Thunderbolt block, Microsoft-account block). A further check, the
standard-user elevation prompt, fails unless you import the separate lockdown file.

Two checks are blocked by the operating system itself. Part 4 writes both values:

```
HKLM\SOFTWARE\Policies\Microsoft\Dsh\AllowNewsAndInterests = 0
HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds\EnableFeeds = 0
```

On Windows 11 24H2 and later the User Choice Protection Driver (`ucpd.sys`) refuses those writes
for every process outside its allow list, elevated or not. The import reports access denied, the
values are never created, and `reg query` replies "unable to find" — which is why the checks keep
failing after a clean import. Confirm with:

```powershell
reg add "HKLM\SOFTWARE\Policies\Microsoft\Dsh" /v AllowNewsAndInterests /t REG_DWORD /d 0 /f
```

"Access is denied" in an elevated window means the block is active and no registry file can fix it.
Toggling Widgets off in Settings changes the user experience but writes user-scope values, so the
machine-wide check still fails. Disabling `ucpd` would restore the write and remove a protection
Microsoft added deliberately — not worth two checks.

The last check fails because of an account name, not a policy. The rule titled "Rename administrator
account" does not look at the built-in account at all: it runs `net user`, reads every local account
name, and passes only when none of them contains `Admin` — or the equivalent in any of the fifteen
languages it matches. One account on this machine still contains that string, so the check fails.
A name like `LocalAdm01` passes; a name like `SysAdmin` does not. Renaming that account to a name
without `Admin` would pass the check; keeping the familiar name costs exactly one check, and is the
choice made here.

## Rolling back

Rollback files delete the values the forward files added; they do not restore whatever was there
before. Pick the mechanism that matches what you need:

| Mechanism | What it does | When to use |
|-----------|--------------|-------------|
| Rollback `.reg` / `.ps1` files | Deletes the values the stage added, restoring absence-of-value behaviour | Clean slate; prior customisations do not matter |
| `reg export` backups in `C:\backup\` | Restores every value that existed before the stage ran | You want the exact prior configuration back |
| System Restore point | Reverts registry and system files to a point in time | Last resort, broadest scope |

See the [backup and rollback guide](docs/backup-rollback-guide.md) for the full sequence.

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
by the author on a Windows 11 Home PC. All settings were reviewed and tested by the author. Use
at your own risk.

## Trademarks

CIS Benchmarks® is a registered trademark of the Center for Internet Security, Inc.
Microsoft and Windows are trademarks of the Microsoft group of companies.
Wazuh is a trademark of Wazuh, Inc. This project is not affiliated with, endorsed by, or sponsored
by any of these organizations.

## Disclaimer

Use at your own risk. Hardening can break legacy devices and lock you out of accounts. Test on
a non-critical machine first and keep a System Restore point.
