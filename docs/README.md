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
| After part 4 | 388 | 51 | 88% |
| With the elevation lockdown imported | 389 | 50 | 88% |

43 checks are not applicable (up from 8 in the original scan). Scan date: Dec 13, 2026.

The last two rows differ by one check. `ConsentPromptBehaviorUser=0` passes one more check but
leaves a standard user unable to elevate, so it now lives in its own file rather than in the
optional bundle.

## The kit

| File | Purpose |
|------|---------|
| `cis-windows11-home.reg` | Part 1: firewall, UAC, Defender, SMB signing, AutoPlay, SmartScreen, LSA |
| `cis-windows11-home-part2.reg` | Part 2: privacy settings, machine-wide screen lock |
| `cis-windows11-home-part3.reg` | Part 3: LSA/NTLM, TCP/IP, Winlogon, event logs |
| `cis-windows11-home-part4.reg` | Part 4: corrected registry paths for the remaining failed checks |
| `cis-windows11-home-part4-optional.reg` | Part 4 settings that change behaviour (printing, RDP, camera, sleep) |
| `cis-windows11-home-elevation-lockdown.reg` | Optional: blocks standard-user elevation entirely. Read the warning inside first |
| `finish-hardening.ps1` | Password policy, SMBv1 removal, Guest account |
| `services-audit.ps1` | Disables CIS-flagged services, sets audit policy |
| `part4-extras.ps1` | Defender real-time protection check, optional account renames and descriptions |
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

`cis-windows11-home-elevation-lockdown.reg` is not part of that bundle. It is a one-value file that
locks standard users out of elevation, so import it only when you have read the header and tested
the recovery route. Undo with `rollback/rollback-elevation-lockdown.reg`.

Before rebooting, check that you can still sign in and elevate. The commands are in section 1 of
the [Part 3 and Part 4 guide](part4-guide.md).

## Lessons learned

- **SCA checks read specific registry paths.** Part 3 wrote some values to the wrong place,
  so they never counted. Part 4 was generated directly from the failed-check list, using the
  exact path and value each check reads. That single step moved the score from 48% to 88%.
- **A value can break a check.** Setting `SpynetReporting` made check 18.10.42.5.2 fail,
  because that check passes only when the value is absent.
- **`.reg` import needs the header on line one.** Comments above
  `Windows Registry Editor Version 5.00` cause "you can only import binary registry files".
- **Standalone PCs can't pass domain checks.** The domain-member checks (2.3.6.x, 18.6.14.1)
  don't apply on a standalone machine.
- **A stricter UAC value costs one check.** `ConsentPromptBehaviorUser=1` keeps the standard-user
  credential prompt working but fails the check that wants elevation denied. That check is now the
  entire difference between the lockdown file and the default setup.
- **Windows can refuse a policy write.** The widgets values are blocked by `ucpd.sys` on 24H2 and
  later. The import reports access denied, creates nothing, and `reg query` says not found.
- **A check can be a substring search, not a rename test.** The administrator rule runs `net user`
  and fails if any account name contains `Admin` in any of fifteen languages. Renaming the built-in
  account changes nothing while another account still carries the string.

## Settings that can bite

| Setting | Effect |
|---------|--------|
| `NoConnectedUser=3` | Blocks Microsoft account sign-in. Check with `Get-LocalUser \| Select Name, PrincipalSource` first. |
| `ConsentPromptBehaviorUser=0` (*elevation lockdown file*) | Standard users cannot elevate at all; Windows shows "This app has been blocked by your administrator" with no password prompt. In its own file because it removes the ordinary way back in. See [UAC prompt behaviour](#what-the-uac-prompt-settings-actually-do) |
| `DisableFileSyncNGSC=1` | Turns off OneDrive file sync |
| `LmCompatibilityLevel=5` | Older NAS drives and printers may fail to connect |
| `DisableDomainCreds=1` | Windows stops saving network passwords |
| SMBv1 removal | Breaks very old printers and scanners |
| Spooler, RDP, Server disabled (optional file) | No printing, incoming RDP or file sharing |
| Camera disabled (optional file) | Webcams stop working in apps |
| Feature updates deferred 180 days (optional file) | Major Windows updates delayed |
| Kerberos RC4 dropped (optional file) | Sets `SupportedEncryptionTypes` to `0x7ffffff8`. RC4-only NAS boxes, printers and Kerberos appliances stop authenticating |
| Password policy (length 14, history 24, lockout 5) | Affects every user at next sign-in |

## Troubleshooting: signed in as admin but not elevated

A common report after the renames: you sign in — or use `runas` — as `LocalAdmf3w0t`, `whoami`
shows that account, `whoami /groups` lists `BUILTIN\Administrators`, and yet every privileged
command still returns **Access is denied**.

This is not a broken account and the rename is not at fault. The account is an administrator; the
**session is running with a filtered token**. Windows UAC hands an administrator two tokens: a
full one used when you elevate, and a medium-integrity one used for normal work. `whoami` reports
the account's group membership, which is identical either way. Membership is not elevation.

### Confirm the cause

```powershell
whoami /groups | findstr /i "Administrators Label"
```

On a filtered token you will see:

- `BUILTIN\Administrators` marked **Group used for deny only**
- `Mandatory Label\Medium Mandatory Level` instead of **High**

A second check, where the privileged tokens read `Disabled` rather than `Enabled`:

```powershell
whoami /priv | findstr /i "SeDebugPrivilege SeTakeOwnership"
```

Then confirm the policy responsible:

```powershell
reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v FilterAdministratorToken
```

`0x1` means the built-in Administrator account runs in Admin Approval Mode, so a `runas` logon as
that account deliberately produces a medium-integrity token. That is the intent of the policy, not
a side effect of hardening the machine.

### The two ways to get an elevated session

| Method | Result | Notes |
|-----------|--------|-------|
| Right-click **Run as administrator** | Full token, High integrity | Works because UAC performs the consent step. Requires `ConsentPromptBehaviorUser` to be `1` or `3` for a standard user to receive the credential prompt |
| `runas /user:LocalAdmf3w0t powershell` | Filtered medium token while `FilterAdministratorToken=1` | Only gives an elevated shell when that policy is `0`. Also needs Secondary Logon (`seclogon`) enabled |

Recommended: right-click, enter the administrator credentials, then run the scripts in that one
window. Elevation belongs to a process, not to a session, so a `runas` window cannot be promoted
after the fact — and each new window needs its own prompt.

```powershell
# inside the elevated window — verify before running anything
whoami /groups | findstr /i "Label"     # expect High Mandatory Level
cd <repo folder>
.\finish-hardening.ps1
.\part4-extras.ps1
gpupdate /force
```

### What the UAC prompt settings actually do

Two values under `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System` control what
you see when elevation is requested. They are often confused with each other.

`ConsentPromptBehaviorAdmin` decides how an **administrator** is asked to approve elevation:

| Value | Behaviour |
|-------|-----------|
| `0` | Elevate without prompting (silent) |
| `1` | Prompt for credentials on the secure desktop |
| `2` | Prompt for consent on the secure desktop |
| `3` | Prompt for credentials |
| `4` | Prompt for consent |
| `5` | Prompt for consent for non-Windows binaries (default) |

`ConsentPromptBehaviorUser` decides what happens when a **standard user** asks for elevation:

| Value | Behaviour |
|-------|-----------|
| `0` | Automatically deny the request — the app is blocked, no prompt |
| `1` | Prompt for an administrator's credentials on the secure desktop |
| `3` | Prompt for credentials (default) |

Only the separate lockdown file sets `ConsentPromptBehaviorUser=0`. The consequence is exact: a
standard user who right-clicks **Run as administrator** gets "This app has been blocked by your
administrator" and no way to type a password. Nothing appears to fail; the prompt simply never
arrives. The main and optional part 4 files leave this value alone.

To restore the prompt, import `rollback/rollback-elevation-lockdown.reg`, or run:

```powershell
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v ConsentPromptBehaviorUser /t REG_DWORD /d 1 /f
```

That sets `1`, which is stricter than the factory default of `3` because it forces the prompt
onto the secure desktop. No reboot is needed — the change takes effect on the next elevation
attempt.

A few behaviours that follow from these values rather than from a fault:

- The secure desktop dims the screen and ignores synthetic input. Scripted tools that try to click
  the prompt will fail; that is the protection working.
- `0` for the administrator value is not recommended on a shared machine, because elevation then
  happens with no confirmation at all.
- If the prompt appears but the password is rejected, the cause is the credential, not the policy —
  check the account with `net user LocalAdmf3w0t` and confirm it is enabled.

### Do not "fix" it by disabling the filter

Setting `FilterAdministratorToken` to `0` makes every process for that account start elevated with
no prompt. It removes the annoyance and removes a core part of what this kit is trying to achieve,
so leave it at `1`. Likewise, avoid `runas /savecred`, which stores the administrator password in
Credential Manager.

A separate failure looks similar but has a different cause: if `runas` refuses to start at all
with error 1058, Secondary Logon (`seclogon`) has been disabled — a CIS item applied by
`services-audit.ps1`. Right-click elevation still works, because it uses UAC rather than
`seclogon`. Re-enable the service with `Set-Service -Name seclogon -StartupType Manual` only if you
want the `runas` route back.

## What still fails (51 checks)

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
| Standard-user elevation prompt (passed only if you import the lockdown file) | 1 |
| Widgets and news, blocked by the OS | 2 |
| Account name contains "Admin" (deliberate; passes if that name changes) | 1 |

### The two checks Windows will not let you set

Part 4 writes both of these:

```
HKLM\SOFTWARE\Policies\Microsoft\Dsh\AllowNewsAndInterests = 0
HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds\EnableFeeds = 0
```

On Windows 11 24H2 and later the User Choice Protection Driver (`ucpd.sys`) refuses those writes
for every process outside its allow list, elevated or not. The import reports access denied, the
values are never created, and `reg query` answers "unable to find" — which reads like a broken
import but is the driver refusing. Confirm in an elevated window:

```powershell
reg add "HKLM\SOFTWARE\Policies\Microsoft\Dsh" /v AllowNewsAndInterests /t REG_DWORD /d 0 /f
```

"Access is denied" means the block is active and no `.reg` file can defeat it. Toggling Widgets off
in Settings changes what you see but writes user-scope values, so the machine-wide check still
fails. Disabling `ucpd` restores the write and removes a protection Microsoft added deliberately —
not a trade worth two checks. Both are recorded as environmental failures.

### The check that is about a name, not a policy

The rule titled "Rename administrator account" does not inspect the built-in account by RID. It
runs `net user`, reads every local account name, and passes only when none of them contains
`Admin` — or the same word in any of the fifteen languages the rule matches, from `Администратор`
to `管理者`. One account on this machine still contains that string, so the check fails.

The distinction matters when choosing a new name. `LocalAdm01` passes because `Adm` is not `Admin`.
`SysAdmin` does not pass. Renaming the offending account to something without `Admin` in it would
pass the check; keeping the familiar name costs exactly one check, and that is the choice made here.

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
