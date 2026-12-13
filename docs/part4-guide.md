# Hardening Update: Part 3 Gotchas + Part 4 Add-on

This update does two things:

1. Lists what to watch for from part 3.
2. Adds part 4, which writes the remaining values to the exact registry paths the failed checks read.

You do not need to undo part 3 wholesale. `rollback-part3.reg` would also remove the values
that earn passes. Roll back only individual values, and only if you hit the problem.

---

## 1. Check before rebooting

### Microsoft account lockout

Part 3 sets `NoConnectedUser=3` ("Users can't add or log on with Microsoft accounts").
Check 2.3.1.1 now passes, so the setting is live.

```powershell
Get-LocalUser | Select-Object Name, Enabled, PrincipalSource
whoami
```

- `PrincipalSource = MicrosoftAccount` -> you could be locked out at next sign-in. Remove it:

```powershell
reg delete "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v NoConnectedUser /f
```

- `PrincipalSource = Local` -> leave it alone.

Removing it costs one passing check (2.3.1.1).

### Sign-in and elevation still work

Run this after each batch, before rebooting, while you still have a working session to
diagnose problems:

```powershell
# Account types
Get-LocalUser | Select-Object Name, Enabled, PrincipalSource, LastLogon

# Current user still holds the Administrators token
whoami /groups | Select-String "S-1-5-32-544"

# Secondary Logon (needed by runas, and by any elevation that asks for credentials)
Get-Service seclogon | Select-Object Name, Status, StartType

# UAC values are what you expect
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" |
    Select-Object EnableLUA, ConsentPromptBehaviorAdmin, ConsentPromptBehaviorUser, PromptOnSecureDesktop
```

A reboot makes these problems harder to see, because a broken sign-in or elevation path only
shows itself at the logon screen.

A `whoami /groups` line that lists Administrators without `Deny` is what an elevated process
looks like. Seeing `Group used for deny only`, or `Mandatory Label\Medium Mandatory Level`, means
the session is filtered even though the account is an administrator.

### If elevation stops working

This only happens if you imported `cis-windows11-home-elevation-lockdown.reg`, which sets
`ConsentPromptBehaviorUser=0`. A standard user who right-clicks and chooses **Run as
administrator** then gets no credential prompt, only a dialog saying the app was blocked by the
administrator. Software still runs normally under the standard account; only elevation is closed.

#### The ordinary recovery: right-click, not `runas`

Because the kit leaves `FilterAdministratorToken=1`, a `runas` shell for `LocalAdmf3w0t` is
filtered to medium integrity and cannot write these keys. So the primary path is a normal UAC
elevation to a full token:

1. Right-click PowerShell, choose **Run as administrator**.
2. Enter `LocalAdmf3w0t` and its password in the credential prompt.
3. Confirm the window is genuinely elevated before using it:

```powershell
whoami /groups | findstr /i "Label"     # expect High Mandatory Level
```

If the credential prompt itself never appears, `ConsentPromptBehaviorUser` is still `0` and you
are going in circles. Boot into Safe Mode instead, described below.

#### Why `runas` gives a filtered shell here

`runas` selects an identity; it does not request elevation. With `FilterAdministratorToken=1`,
which this kit sets, the built-in Administrator runs in Admin Approval Mode and receives a
medium-integrity token, so writing to protected keys fails with Access is denied even though
`whoami` shows the administrator account. If you must use `runas`, elevate from inside it:

```powershell
runas /user:LocalAdmf3w0t powershell
```

then, in that window:

```powershell
Start-Process powershell -Verb RunAs
```

The request now comes from an administrator, so it meets `ConsentPromptBehaviorAdmin` and a
consent prompt appears normally. `runas` also requires Secondary Logon (`seclogon`) to be running;
if it returns error 1058, the service has been disabled by `services-audit.ps1` and right-click
elevation is the way through.

#### If neither works, use Safe Mode

The built-in Administrator is also usable in Safe Mode even when the account is disabled. Renaming
it does not change its identity, so it is still the account Safe Mode unlocks:

1. Hold **Shift** while choosing **Restart**.
2. Choose **Troubleshoot -> Advanced options -> Startup Settings -> Restart**.
3. Press **4** (Safe Mode) or **5** (Safe Mode with Networking).
4. Sign in with the built-in account's current name, such as `LocalAdmf3w0t`.

Safe Mode only bypasses the disabled state when no other enabled local administrator exists. If
the login is refused, another admin account is enabled and should be used instead, or restore the
System Restore point taken before the import.

#### Once you are in an elevated shell

```powershell
# Re-enable the account permanently, if it was disabled
net user LocalAdmf3w0t /active:yes

# Restore the credential prompt for standard users
reg import rollback\rollback-elevation-lockdown.reg
```

That rollback writes `ConsentPromptBehaviorUser=1`, which restores the credential prompt and costs
the single check the lockdown file was earning. Leaving it at `0` keeps the stricter posture, but
you must then elevate from an administrator session whenever you need it.

If no password is set on the built-in account, set one before you close the window:

```powershell
net user LocalAdmf3w0t *
```

BitLocker, if enabled, requires the recovery key to reach the Safe Mode or recovery screens.

---

## 2. Part 3 values with a user-visible effect

| Setting | What it can do | Revert |
|---------|----------------|--------|
| `NoConnectedUser=3` | Blocks sign-in with a Microsoft account | `reg delete "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v NoConnectedUser /f` |
| `DisableFileSyncNGSC=1` | Turns off OneDrive file sync | `reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows\OneDrive" /v DisableFileSyncNGSC /f` |
| `LmCompatibilityLevel=5`, `NTLMMinClientSec`, `NTLMMinServerSec` | Older NAS drives, printers and scanners may fail to connect | `reg delete "HKLM\SYSTEM\CurrentControlSet\Control\Lsa" /v LmCompatibilityLevel /f` |
| `DisableDomainCreds=1` | Windows stops saving network passwords | `reg delete "HKLM\SYSTEM\CurrentControlSet\Control\Lsa" /v DisableDomainCreds /f` |
| `AutoAdminLogon=0` | Turns off automatic sign-in, if you used it | Re-enable in `netplwiz` |
| `InactivityTimeoutSecs=900` | Locks the PC after 15 minutes idle | Delete the value under `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System` |

NTLM session security values:

```powershell
reg delete "HKLM\SYSTEM\CurrentControlSet\Control\Lsa\MSV1_0" /v NTLMMinClientSec /f
reg delete "HKLM\SYSTEM\CurrentControlSet\Control\Lsa\MSV1_0" /v NTLMMinServerSec /f
```

**Safe to leave:** Netlogon secure-channel values, TCP/IP and MSS values, event log sizes,
SEHOP, SafeDllSearchMode, WDigest, NetBIOS node type, DNS-over-HTTPS, LLTD and font provider settings.

---

## 3. Why many checks still failed

- **Values in the wrong place.** Some part 3 values went to paths the checks do not read, so they earn nothing. They are inert and can stay. Examples: firewall logging under `SYSTEM\...\FirewallPolicy`, `SupportedEncryptionTypes` under `Control\Lsa\Kerberos`, `ScRemoveOption` under `Policies\System`, and Cortana/search and guest-logon values under the wrong policy keys.
- **A part 1 value conflicts with a check.** `SpynetReporting=2` makes check 18.10.42.5.2 fail because that check passes only when the value is absent. Part 4 deletes it.
- **Domain-only checks.** 2.3.6.1-2.3.6.6 and 18.6.14.1 appear to be domain-member settings and are not satisfiable on a standalone PC.

---

## 4. Part 4 files

Built from the failed checks in `checks-1.csv`.

| File | Purpose |
|------|---------|
| `cis-windows11-home-part4.reg` | Main file. About 150 checks. No major functional impact. |
| `cis-windows11-home-part4-optional.reg` | About 22 checks. Can change behaviour. Import only if you accept the impact. |
| `cis-windows11-home-elevation-lockdown.reg` | One check. Denies standard-user elevation completely. Separate file for that reason. |
| `part4-extras.ps1` | Defender real-time protection diagnosis, optional account renames (`-RenameAccounts`). |
| `rollback-part4.reg` | Reverts both part 4 `.reg` files. Service start types return to Windows defaults. |
| `rollback/rollback-elevation-lockdown.reg` | Restores the standard-user credential prompt (`ConsentPromptBehaviorUser=1`). |

### Before you apply

1. Keep or take a System Restore point.
2. Export keys part 4 touches that earlier backups did not cover:

```powershell
reg export "HKLM\SYSTEM\CurrentControlSet\Control\SAM" C:\backup\sam-before.reg /y
reg export "HKLM\SYSTEM\CurrentControlSet\Services\Spooler" C:\backup\spooler-before.reg /y
reg export "HKLM\SYSTEM\CurrentControlSet\Services\TermService" C:\backup\termservice-before.reg /y
reg export "HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer" C:\backup\lanmanserver-before.reg /y
reg export "HKLM\SOFTWARE\Microsoft\Cryptography\Wintrust" C:\backup\wintrust-before.reg /y
reg export "HKLM\SOFTWARE\Policies" C:\backup\policies-before-part4.reg /y
```

3. Resolve the Microsoft account question (section 1).
4. Run the sign-in and elevation checks from section 1 before you reboot.

### Apply order
**Only perform the Optional part 4 registry load after you have checked what changes (see section 5).**

| Step | Action |
|------|--------|
| 1 | `reg import cis-windows11-home-part4.reg` |
| 2 | Optional: `reg import cis-windows11-home-part4-optional.reg` |
| 3 | `powershell -ExecutionPolicy Bypass -File .\part4-extras.ps1` |
| 4 | `gpupdate /force` |
| 5 | Reboot |

> The optional file must come **after** the main file. Both write
> `SupportedEncryptionTypes` under `Policies\System\Kerberos\Parameters`, and the optional file's
> value is the one that sticks. Import it first and the main file quietly puts RC4 back.

> `cis-windows11-home-elevation-lockdown.reg` is a separate step, not part of this table. Import it
> only if you have read the warning in its header and tested the recovery route in section 1.

---

## 5. What part 4 changes

### Main file

- **Firewall:** notifications off, logging path/size/dropped/successful for all three profiles, public profile ignores local rules.
- **Network:** insecure guest logons off, peer networking off, network bridge/ICS restrictions, Windows Connect Now registrars, RPC and printer-spooler hardening.
- **Credentials and sign-in:** smart card removal lock, CredSSP oracle remediation, protected credentials delegation, custom SSP/AP loading blocked, sign-in screen privacy settings, password reveal off, security questions off.
- **Telemetry and consumer features:** CEIP, handwriting data sharing, feedback notifications, OneSettings, diagnostic log and dump limits, online tips, widgets/news, GameDVR.
- **Defender:** file hash computation, generic reports off, removable drive and email scanning on, SmartScreen set to Block (no bypass).
- **Remote Desktop and WinRM policies:** redirection blocked, password prompt, SSL security layer, idle and disconnect timeouts, WinRM digest/RunAs/remote shell off.
- **Updates:** no auto-restart with logged-on users, "Pause updates" removed.
- **Audit and logging:** legacy audit override on, process creation command line, PowerShell transcription.
- **Cleanup:** deletes `SpynetReporting`.

Effects worth knowing:

- Public firewall profile ignoring local rules can block apps on public Wi-Fi.
- PowerShell transcription writes transcript files.
- SmartScreen at Block removes the "run anyway" option.
- CredSSP "Force Updated Clients" can block Remote Desktop to unpatched servers.

### Optional file

| Change | Effect |
|--------|--------|
| Print Spooler, Remote Desktop (TermService), Server (LanmanServer) disabled | No printing, no incoming RDP, no file sharing |
| Camera disabled | **Webcams stop working in apps** |
| Location off | Location services disabled |
| App Installer disabled, non-admin app installs blocked | MSIX installs and Store app installs by standard users blocked |
| Standby network and S1-S3 sleep disabled | Sleep behaviour changes |
| Cloud notifications off, Wi-Fi dropped when Ethernet connected | Fewer notifications; Wi-Fi turns off when wired |
| Kernel DMA enumeration blocked | Some external DMA devices blocked |
| Defender ASR rules and Network Protection | Can block legitimate apps or sites; inactive while real-time protection is off |
| Feature updates deferred 180 days | **Major Windows updates delayed** |
| Kerberos RC4 dropped (`SupportedEncryptionTypes=0x7FFFFFF8`) | **RC4-only NAS boxes, printers and Kerberos appliances stop authenticating.** The main file keeps `0x7FFFFFFC`, which still passes the check; this row is the opt-in tightening |
| Legal notice at logon | Banner shown at every sign-in |

The optional file no longer touches UAC. Standard users keep the credential prompt, so right-click
**Run as administrator** still works, and the score reflects that: 388 passed, 51 failed, instead
of 389/50.

### Elevation lockdown file

| Change | Effect |
|--------|--------|
| `ConsentPromptBehaviorUser=0` | **Standard users cannot elevate at all.** No password prompt and no consent prompt; the app is blocked and never starts |

This is the one setting that used to ride along inside the optional bundle. It was moved out
because it removes the ordinary way back in, and that is a different kind of change from
disabling a printer. Importing it gains exactly one check.

Recovery does not depend on `runas`. This kit leaves `FilterAdministratorToken=1`, so a `runas`
shell for the built-in administrator is filtered and cannot write the value back. Use right-click
**Run as administrator**, enter the administrator credentials, then import the rollback:

```powershell
reg import rollback\rollback-elevation-lockdown.reg
```

If even the credential prompt is unavailable, use the Safe Mode route in section 1. BitLocker
requires its recovery key to reach those screens.

---

## 6. Not included in part 4

These account for most of the remaining failures:

| Group | Reason |
|-------|--------|
| BitLocker policies (about 18 checks) | Only meaningful when managing BitLocker; PIN/key settings can affect boot |
| Virtualization-based security (6) | Can cause driver and performance problems |
| LAPS (7) | Requires Active Directory or Entra |
| Microsoft Store removal (4) | Breaks the Store |
| Blocking Microsoft accounts (18.10.41.1) | Can lock you out of Microsoft-account sign-in |
| IPv6 disable | Breaks networking features |
| Thunderbolt device block (18.9.7.1.2) | Blocks Thunderbolt peripherals |
| Domain-member checks (2.3.6.x, 18.6.14.1) | Appear domain-only |
| Services not installed (5.35, 5.40) | Nothing to disable |
| Standard-user elevation prompt | Passes only with the lockdown file; left failing on purpose so standard users can elevate |

---

## 7. Account renaming and Defender real-time protection

Checks 2.3.1.4 and 2.3.1.5 fail when `net user` output contains "Admin" or "Guest" names:

```powershell
powershell -ExecutionPolicy Bypass -File .\part4-extras.ps1 -RenameAccounts
```

This renames Administrator to `LocalAdmf3w0t` and Guest to `Visitor06s4d`, then confirms each
rename with `Get-LocalUser`. A rename that did not take prints FAILED instead of a success
message, so a silent failure is visible in the output. Any other account whose name contains
"admin" or "guest" still matches.

If real-time protection stays off after the script runs, Tamper Protection may be rejecting the
change, or a third-party antivirus may own protection. The script prints which of the two it
suspects.

---

## 8. Rolling back

| What | How |
|------|-----|
| Single part 3 value | The `reg delete` commands in section 2 |
| All of part 3 | `reg import rollback-part3.reg` (loses the passing checks too) |
| Part 4 (main + optional) | `reg import rollback-part4.reg` |
| Elevation lockdown | `reg import rollback\rollback-elevation-lockdown.reg` |
| Exact prior state | Imports from `C:\backup\` and `C:\backup\part3\` |

`rollback-part4.reg` restores `ShellSmartScreenLevel` to Warn and `SpynetReporting` to 2 (the
part 1 values), sets Spooler and Server to Automatic and TermService to Manual, and deletes every
other value part 4 added. Reboot after any rollback.

Because both part 4 files write `SupportedEncryptionTypes`, the rollback deletes the value outright
rather than restoring `0x7FFFFFFC`. Absence is the Windows default, which allows RC4 again.

`rollback-elevation-lockdown.reg` is different: it writes `ConsentPromptBehaviorUser=1` rather than
deleting the value. The credential prompt returns immediately, without a reboot, and the score
drops by the single check the lockdown file was earning.

---

## Expected result

A reboot, `gpupdate /force` and a rescan (if applicable) are needed.
