# Windows 11 Home Hardening - Backup & Rollback Guide

This guide covers how to back up and roll back the CIS hardening changes
on a **physical Windows 11 Home PC** (no VM snapshots available).

Apply these steps **before** importing any hardening `.reg` file or running
any of the helper scripts.

The hardening set now has four apply stages:

- `cis-windows11-home.reg` (part 1 - core security)
- `cis-windows11-home-part2.reg` (part 2 - privacy + machine-wide extras)
- `cis-windows11-home-part3.reg` (part 3 - LSA, network, MSS, firewall logging, event logs)
- `finish-hardening.ps1` + `services-audit.ps1` (non-registry settings)

---

## 1. Create a System Restore point

System Restore is often disabled by default on Home. Enable it once, then
create a checkpoint.

```powershell
Enable-ComputerRestore -Drive "C:\"
Checkpoint-Computer -Description "Before CIS hardening" -RestorePointType MODIFY_SETTINGS
```

To undo later:

1. Start -> type **Create a restore point** -> open it.
2. Click **System Restore**.
3. Select **Before CIS hardening** and follow the wizard.

> System Restore reverts registry and system files together. It does **not**
> touch personal documents, and it does **not** cleanly undo SMBv1 removal.

---

## 2. Back up before parts 1 and 2

Run in an elevated PowerShell:

```powershell
mkdir C:\backup -Force
reg export "HKLM\SOFTWARE\Policies" C:\backup\policies-before.reg /y
reg export "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies" C:\backup\win-policies-before.reg /y
reg export "HKLM\SYSTEM\CurrentControlSet\Control\Lsa" C:\backup\lsa-before.reg /y
reg export "HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters" C:\backup\smb-before.reg /y
```

These capture the policy, LSA, and SMB keys parts 1 and 2 touch, so you can
restore them value-for-value.

---

## 3. Back up before part 3 and services (run `backup-before-part3.ps1`)

Part 3 writes to keys the earlier export does not include (MSV1_0, Kerberos,
Netlogon, Tcpip/Tcpip6, Winlogon, EventLog, NetBT, WDigest, firewall logging),
and the services script changes service startup states that no `.reg` can undo.

Run the prepared backup script:

```powershell
powershell -ExecutionPolicy Bypass -File .\backup-before-part3.ps1
```

It automatically:

- Exports the ~21 registry keys part 3 touches into `C:\backup\part3\`.
- Saves every service's Status and StartType to a timestamped
  `services-before-<timestamp>.csv`.
- Writes `services-before.csv` only if it does not already exist. Later runs
  keep the original baseline, because a snapshot taken after hardening would
  record disabled services and the rollback would restore them to Disabled.
- Backs up the audit policy with `auditpol /backup`.

---

## 4. Export the local security policy

Password, lockout, and account rules live in the security database, not the
registry. Export them so you can restore the exact prior state:

```powershell
secedit /export /cfg C:\backup\security-before.inf
```

This is the only backup that captures the password/lockout policy set by
`finish-hardening.ps1`.

---

## 5. Optional but recommended: full system image

The closest thing to a VM snapshot on a physical PC. Use either:

- **Built-in:** Control Panel -> Backup and Restore (Windows 7) -> Create a system image.
  Save it to an external drive.
- **Free third-party:** Macrium Reflect (free edition) or similar.

A full image lets you restore the entire drive and be exactly where you
started, no key-hunting.

---

## 6. Applying the hardening (order)

1. `reg import cis-windows11-home.reg`
2. `reg import cis-windows11-home-part2.reg`
3. `reg import cis-windows11-home-part3.reg`
4. `powershell -ExecutionPolicy Bypass -File .\finish-hardening.ps1`
5. `powershell -ExecutionPolicy Bypass -File .\services-audit.ps1`
6. `gpupdate /force`
7. Reboot.
8. Test: printing, USB/AutoPlay, login/password change, remote access, file sharing.

> `services-audit.ps1` disables ~30 CIS-flagged services. The risky ones
> (Spooler, LanmanServer, TermService) are commented out so you do not break
> printing, file sharing, or RDP by accident. Uncomment only if intended.

> `finish-hardening.ps1` checks every step and exits 1 if anything fails.
> It verifies the password and lockout policy by exporting the security
> policy with `secedit`. If that export cannot run, the script reports
> INCOMPLETE even though the settings were probably applied. Before you
> troubleshoot a mismatch, confirm by hand:
>
> ```powershell
> net accounts
> secedit /export /cfg $env:TEMP\secpol.inf
> Get-Content $env:TEMP\secpol.inf | Select-String 'MinimumPasswordLength'
> ```
>
> A genuine MISMATCH line names the key that did not take. An "Export
> security policy" failure is a tooling problem, not a policy problem.

---

## 7. Rolling back

### Registry changes - parts 1 and 2

```powershell
reg import rollback-cis-windows11.reg
```

Removes every value parts 1 and 2 added, restoring OS defaults.

### Registry changes - part 3

```powershell
reg import rollback-part3.reg
```

Removes every value part 3 added.

### Account / password policy + SMBv1

```powershell
powershell -ExecutionPolicy Bypass -File .\rollback-finish-hardening.ps1
```

### Restore disabled services (part 3)

Use the rollback script. It reads the snapshot and re-enables only the
services `services-audit.ps1` disables, leaving every other service alone:

```powershell
powershell -ExecutionPolicy Bypass -File .\rollback\rollback-services-audit.ps1
```

It prefers `services-before.csv` when present and otherwise takes the newest
`services-before-*.csv`. Keep the repository layout intact: the script reads
the shared service list from `scripts\services-cis-list.ps1`.

To restore one service by hand:

```powershell
Import-Csv C:\backup\part3\services-before.csv |
  Where-Object Name -eq 'Spooler' |
  ForEach-Object { Set-Service -Name $_.Name -StartupType $_.StartType; Start-Service $_.Name }
```

### Restore the audit policy

```powershell
auditpol /restore /file:"C:\backup\part3\audit-before.csv"
```

### Restore the exact security policy (instead of defaults)

```powershell
secedit /configure /db C:\Windows\security\local.sdb /cfg C:\backup\security-before.inf /areas SECURITYPOLICY
```

### Restore exported registry keys (targeted, parts 1 and 2)

```powershell
reg import C:\backup\policies-before.reg
reg import C:\backup\lsa-before.reg
reg import C:\backup\smb-before.reg
```

### Part 3 keys, if you prefer the raw exports over the rollback reg

```powershell
Get-ChildItem C:\backup\part3\*.reg | ForEach-Object { reg import $_.FullName }
```

### Last resort: system image or System Restore

- System image: boot the recovery media and restore the image.
- System Restore: Create a restore point -> System Restore -> pick the checkpoint.

Reboot after any rollback - UAC, Defender, and the policy engine need it.

---

## Quick reference

| Action | Command |
|--------|---------|
| Enable + create restore point | `Enable-ComputerRestore -Drive "C:\"` then `Checkpoint-Computer -Description "Before CIS hardening"` |
| Export keys (parts 1-2) | `reg export "<key>" C:\backup\<name>.reg /y` |
| Backup part 3 + services + audit | `backup-before-part3.ps1` |
| Export security policy | `secedit /export /cfg C:\backup\security-before.inf` |
| Apply hardening | part1 -> part2 -> part3 -> `finish-hardening.ps1` -> `services-audit.ps1` |
| Roll back parts 1-2 | `reg import rollback-cis-windows11.reg` |
| Roll back part 3 | `reg import rollback-part3.reg` |
| Roll back policy/SMBv1 | `rollback-finish-hardening.ps1` |
| Restore all disabled services | `rollback\rollback-services-audit.ps1` |
| Restore one service | `Import-Csv ... services-before.csv` -> `Set-Service` |
| Restore audit policy | `auditpol /restore /file:...audit-before.csv` |
| Restore exact policy | `secedit /configure /db ... /cfg C:\backup\security-before.inf /areas SECURITYPOLICY` |

---

## The golden rule

For every change, know the undo **before** you make it:

- Registry parts 1-2 -> `rollback-cis-windows11.reg` or exported keys.
- Registry part 3 -> `rollback-part3.reg` or the `C:\backup\part3` exports.
- Services -> `rollback-services-audit.ps1` (StartType snapshot).
- Audit policy -> `auditpol /restore`.
- Password/lockout policy -> `secedit` restore or `net accounts` defaults.
- SMBv1 -> re-enable the Windows feature.
- SCA policy -> swap the YAML file and restart the manager.

Take the restore point and exports first, test on one pilot PC, and image the
known-good state before rolling out to the rest.
