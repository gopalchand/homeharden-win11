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

# Secondary Logon running (needed for ConsentPromptBehaviorUser=0)
Get-Service seclogon | Select-Object Name, Status, StartType

# UAC values are what you expect
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" |
    Select-Object EnableLUA, ConsentPromptBehaviorAdmin, ConsentPromptBehaviorUser, PromptOnSecureDesktop
```

A reboot makes these problems harder to see, because a broken sign-in or elevation path only
shows itself at the logon screen.

### If elevation stops working

`ConsentPromptBehaviorUser=0` in the optional file sets the elevation prompt for standard users
to *automatically deny*. A standard user who right-clicks and chooses **Run as administrator**
gets no credential prompt, only a dialog saying the app was blocked by the administrator. Software
still runs normally under the standard account; only elevation is closed.

#### From the same desktop, with `runas`

You do not have to reboot or sign in anywhere else. From an ordinary prompt:

```powershell
runas /user:LocalAdmf3w0t cmd
```

This asks for that account's password in the current window and opens a new console under it. It
uses Secondary Logon (`seclogon`), so it keeps working while every elevation prompt is denied.

The account must be enabled and have a password. `runas` selects an identity; it does not request
elevation. For the built-in Administrator that distinction usually does not matter, because the
full-token behaviour is on by default (`FilterAdministratorToken=0`). Confirm it rather than
assume, in the new window:

```powershell
whoami
whoami /groups | findstr /i "S-1-5-32-544"
```

If the Administrators line does not say `Deny`, the console is genuinely elevated and the `reg add`
and `net user` commands below can be run there directly.

If hardening set `FilterAdministratorToken=1`, that account is in Admin Approval Mode and a
`runas` shell is filtered. In that case:

```powershell
runas /user:LocalAdmf3w0t powershell
```

and inside that window:

```powershell
Start-Process powershell -Verb RunAs
```

The request now comes from an administrator, so it meets `ConsentPromptBehaviorAdmin` instead of
the standard-user deny, and a consent prompt appears normally.

#### If `runas` is unavailable, use Safe Mode

The built-in Administrator is also usable in Safe Mode even when the account is disabled. Renaming
it does not change its identity, so it is still the account Safe Mode unlocks:

1. Hold **Shift** while choosing **Restart**.
2. Choose **Troubleshoot -> Advanced options -> Startup Settings -> Restart**.
3. Press **4** (Safe Mode) or **5** (Safe Mode with Networking).
4. Sign in with the built-in account's current name, such as `LocalAdmf3w0t`.

Safe Mode only bypasses the disabled state when no other enabled local administrator exists. If
the login is refused, another admin account is enabled and should be used instead, or restore the
System Restore point taken before the optional import.

#### Once you are in an elevated shell

```powershell
# Re-enable the account permanently
net user LocalAdmf3w0t /active:yes

# Restore the credential prompt for standard users
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v ConsentPromptBehaviorUser /t REG_DWORD /d 1 /f
```

Setting `ConsentPromptBehaviorUser` back to `1` costs one passing check. Leaving it at `0` keeps
the stricter posture, but you must then use `runas` (or sign in as the administrator) whenever you
need elevation.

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
| `part4-extras.ps1` | Defender real-time protection diagnosis, optional account renames (`-RenameAccounts`). |
| `rollback-part4.reg` | Reverts both .reg files. Service start types return to Windows defaults. |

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
| 2 |  Optional: `reg import cis-windows11-home-part4-optional.reg`|
| 3 | `powershell -ExecutionPolicy Bypass -File .\part4-extras.ps1` |
| 4 | `gpupdate /force` |
| 5 | Reboot |

> The optional file must come **after** the main file. Both write
> `SupportedEncryptionTypes` under `Policies\System\Kerberos\Parameters`, and the optional file's
> value is the one that sticks. Import it first and the main file quietly puts RC4 back.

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
| `ConsentPromptBehaviorUser=0` | **Standard users cannot elevate with credentials**; Windows shows "This app has been blocked by your administrator" with no password prompt |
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

With `ConsentPromptBehaviorUser=0`, standard users get no consent prompt at all; they must type
administrator credentials to elevate. That path depends on the Secondary Logon service
(`seclogon`), which `services-audit.ps1` leaves running on purpose. Do not disable Secondary
Logon afterwards, or standard users lose the ability to supply alternate credentials.

If elevation is already closed off on your machine, see "If elevation stops working" in section 1
for the `runas` route and the Safe Mode fallback.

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
| Exact prior state | Imports from `C:\backup\` and `C:\backup\part3\` |

`rollback-part4.reg` restores `ShellSmartScreenLevel` to Warn and `SpynetReporting` to 2 (the
part 1 values), sets Spooler and Server to Automatic and TermService to Manual, and deletes every
other value part 4 added. Reboot after any rollback.

Because both part 4 files write `SupportedEncryptionTypes`, the rollback deletes the value outright
rather than restoring `0x7FFFFFFC`. Absence is the Windows default, which allows RC4 again.

---

## Expected result

A reboot, `gpupdate /force` and a rescan (if applicable) are needed.
