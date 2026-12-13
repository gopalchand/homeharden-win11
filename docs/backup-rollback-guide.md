# Backup and Rollback Guide

How to undo the hardening safely, and what to have in place before you start.

## Before you apply anything

1. **System Restore point.** On a physical PC this is your main safety net, not a VM snapshot.

   ```powershell
   Checkpoint-Computer -Description "Before CIS Home hardening" -RestorePointType MODIFY_SETTINGS
   ```

2. **Registry, service and audit backups.** `backup-before-part3.ps1` exports the keys that
   parts 3 and 4 change, saves every service's start type to `services-before.csv`, and backs
   up the audit policy, all under `C:\backup\part3`.

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\backup-before-part3.ps1
   ```

3. **Keep the exports.** Copy `C:\backup` somewhere off the machine too, in case you cannot
   boot into a working desktop.

## What the rollbacks do, and what they do not

| File | Reverts | Notes |
|------|---------|-------|
| `rollback-part3.reg` | Part 3 registry values | Deletes the values; does not restore any prior value |
| `rollback-part4.reg` | Part 4 main + optional | Deletes added values; puts service start types back to Windows defaults |
| `rollback-finish-hardening.ps1` | Password/lockout policy, SMBv1 | Returns policy to defaults, re-enables SMBv1; leaves Guest disabled |
| `rollback-services-audit.ps1` | Disabled services, audit policy | Restores from `services-before.csv` and the auditpol backup in `C:\backup\part3` |

Important: the `.reg` rollbacks **delete** values. They do not put back whatever was there
before. For an exact restore, import the matching `reg export` file from your backup folder, or
use System Restore.

There is no rollback for part 1 or part 2. Undo individual settings with `reg delete`, or
restore the affected keys from a `reg export` you took before applying them.

## Rolling back one value

```powershell
reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows\OneDrive" /v DisableFileSyncNGSC /f
```

Use this when a single setting causes a problem, rather than reverting a whole part.

## Rolling back everything

```powershell
reg import rollback-part4.reg
reg import rollback-part3.reg
powershell -ExecutionPolicy Bypass -File .\rollback-services-audit.ps1
powershell -ExecutionPolicy Bypass -File .\rollback-finish-hardening.ps1
```

Then reboot. Restore individual part 1 and part 2 values from your exports if needed.

## If you get locked out

- Try another local administrator account.
- Boot into Safe Mode and import the rollback files, or run System Restore.
- From Windows Recovery, System Restore is usually the fastest route back.

## After a rollback

Reboot, run `gpupdate /force`, and re-scan with the Wazuh agent to confirm the checks have
flipped back to their previous state.
