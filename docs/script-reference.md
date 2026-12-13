# EXPERIMENTAL: CIS Windows 11 Home Hardening - Script Reference

Please read the README first.

This document explains what each hardening file does, setting by setting.
Read it before applying anything so you know exactly what will change.

File groups:

- `cis-windows11-home.reg` - part 1, core security
- `cis-windows11-home-part2.reg` - part 2, privacy + machine-wide extras
- `cis-windows11-home-part3.reg` - part 3, LSA / network / MSS / firewall logging / event logs
- `cis-windows11-home-part4.reg` - part 4, exact registry paths for the remaining failed checks
- `cis-windows11-home-part4-optional.reg` - part 4 settings with a behaviour change
- `cis-windows11-home-elevation-lockdown.reg` - optional single value that blocks standard-user elevation
- `finish-hardening.ps1` - settings that cannot be done via the registry
- `services-audit.ps1` - service disabling + audit policy
- `part4-extras.ps1` - Defender real-time protection, optional account renames and descriptions
- `backup-before-part3.ps1` - registry exports, service snapshot, audit policy backup
- `rollback-*` - one rollback per apply stage

---

## 1. `cis-windows11-home.reg` (core security)

Applies via: `reg import cis-windows11-home.reg` (elevated).

| Area | What it sets | Effect |
|------|--------------|--------|
| Windows Firewall | `EnableFirewall=1` on Domain, Standard, Public | Firewall on for all network types |
| UAC | `EnableLUA=1`, `ConsentPromptBehaviorAdmin=2`, `PromptOnSecureDesktop=1`, installer detection, admin approval | Full UAC prompts on the secure desktop |
| Defender | PUA on, real-time on, cloud/Spynet advanced, sample submission | Defender fully active with PUA blocking |
| SMB | `SMB1=0`, `RequireSecuritySignature=1` (server + workstation) | SMBv1 off, SMB signing required |
| LLMNR | `EnableMulticast=0` | Link-local multicast name resolution off |
| Remote Desktop | `fDenyTSConnections=1` | Incoming RDP blocked |
| AutoPlay / AutoRun | `DisableAutoplay=1`, `NoDriveTypeAutoRun=0xFF`, `NoAutorun=1` | No auto-run on any drive |
| SmartScreen | `SmartScreenEnabled=Warn` | App and browser SmartScreen on |
| Windows Script Host | `Enabled=0` | `.vbs` / `.js` scripts blocked |
| Telemetry | `AllowTelemetry=1` | Diagnostic data at minimum (Basic) |
| PowerShell logging | `EnableScriptBlockLogging=1` | Script block logging on |
| LSA hardening | `RestrictAnonymous=1`, `NoLMHash=1`, `LimitBlankPasswordUse=1` | Blocks anonymous enum, no LM hash, no blank-password network logon |
| Screen saver lock | `ScreenSaveActive=1`, `ScreenSaverIsSecure=1`, `ScreenSaveTimeOut=900` (HKCU) | Locks after 15 min, needs password (current user only) |

---

## 2. `cis-windows11-home-part2.reg` (privacy + extras)

Applies via: `reg import cis-windows11-home-part2.reg` (elevated).

| Area | What it sets | Effect |
|------|--------------|--------|
| Consumer features | `DisableWindowsConsumerFeatures=1` | No suggested apps / promotional content |
| Cortana | `AllowCortana=0` | Cortana disabled |
| Advertising ID | `DisabledByGroupPolicy=1` | Ad tracking ID off |
| Remote Assistance | `fAllowToGetHelp=0` | Unsolicited Remote Assistance blocked |
| Error Reporting | `Disabled=1` | Windows Error Reporting off |
| Wi-Fi Sense | `AutoConnectAllowedOEM=0` | Hotspot auto-sharing off |
| Controlled Folder Access | `EnableControlledFolderAccess=1` | Ransomware protection on |
| Settings sync | `DisableSettingSync=2` | Microsoft account settings sync off |
| Screen saver (all users) | HKLM screen saver keys | Locks for every user, not just one |
| Last user name | `DontDisplayLastUserName=1` | Login screen hides last logged-on user |

---

## 3. `cis-windows11-home-part3.reg` (LSA / network / MSS / logs)

Applies via: `reg import cis-windows11-home-part3.reg` (elevated). This is the
bulk of the registry-settable checks parts 1 and 2 did not cover.

| Area | What it sets | Effect |
|------|--------------|--------|
| LSA | `LmCompatibilityLevel=5`, `DisableDomainCreds=1`, `UseMachineId=1`, anonymous restrictions | NTLMv2 only, no credential caching, hardened anonymous access |
| NTLM session security | `NTLMMinClientSec`/`NTLMMinServerSec=0x20080000`, `allownullsessionfallback=0` | Require NTLMv2 + 128-bit + no NULL fallback |
| Kerberos (inert) | `SupportedEncryptionTypes` under `Control\Lsa\Kerberos` | The check reads the `Policies\System` path, which part 4 writes. This copy earns nothing and can stay |
| PKU2U | `AllowOnlineID=0` | Blocks online-identity PKU2U auth |
| Netlogon | `RequireSignOrSeal=1`, `SealSecureChannel=1`, `SignSecureChannel=1`, `RequireStrongKey=1`, `MaximumPasswordAge=30` | Signed/sealed secure channel, strong key |
| SMB server | `AutoDisconnect=15`, `EnableForcedLogOff=1`, `SMBServerNameHardeningLevel=1`, `RestrictNullSessAccess=1`, empty NullSessionPipes/Shares | Session idle timeout, SPN validation, no null sessions |
| SMB client | `EnablePlainTextPassword=0`, `AllowInsecureGuestAuth=0` | No plaintext passwords, no insecure guest logons |
| Session Manager | `SafeDllSearchMode=1`, `ProtectionMode=1`, `ObCaseInsensitive=1` | Safe DLL search, object protection |
| SEHOP | `DisableExceptionChainValidation=0` | SEH overwrite protection on |
| WDigest | `UseLogonCredential=0` | No plaintext creds in memory |
| NetBIOS | `NodeType=2` | P-node (point-to-point) name resolution |
| MSS / TCPIP | `DisableIPSourceRouting=2`, `EnableICMPRedirect=0`, `KeepAliveTime=300000`, `TcpMaxDataRetransmissions=3`, `NoNameReleaseOnDemand=1` | Anti-spoofing, no source routing / ICMP redirect |
| MSS / TCPIP6 | `DisableIPSourceRouting=2`, `TcpMaxDataRetransmissions=3` | Same protections for IPv6 |
| Interactive logon | `DisableCAD=0`, `InactivityTimeoutSecs=900`, `MaxDevicePasswordFailedAttempts=10`, `ScRemoveOption=1`, `NoConnectedUser=3` | CAD required, 15-min lock, machine lockout, smart-card lock, block MS accounts |
| Winlogon | `AutoAdminLogon=0`, `CachedLogonsCount=4`, `PasswordExpiryWarning=14` | No auto-logon, limited cached logons, 14-day warning |
| DNS / DoH | `DoHPolicy=2`, `EnableNetbios=0`, `EnableMulticast=0` | DoH allowed, NetBIOS off on public, LLMNR off |
| Firewall logging | `DefaultInboundAction=1`, `LogDroppedPackets=1`, `LogSuccessfulConnections=1`, `LogFileSize=16384`, per-profile | Block inbound default, full logging |
| Firewall public | `AllowLocalPolicyMerge=0`, `AllowLocalIPsecPolicyMerge=0` | Local rules cannot override public profile |
| Event logs | Security `MaxSize=196608`, others `32768`, `Retention=0` | Larger logs, overwrite as needed |
| Search / Cortana | `AllowCloudSearch=0`, `AllowCortanaAboveLock=0`, `AllowSearchToUseLocation=0` | Search privacy tightened |
| OneDrive / clipboard / fonts / LLTD | `DisableFileSyncNGSC=1`, `DisableCloudClipboardIntegration=1`, `EnableFontProviders=0`, `EnableLLTDIO=0`, `EnableRspndr=0` | OneDrive sync off, no cloud clipboard, no network font/LLTD |

> Reboot and run `gpupdate /force` after import - many of these are policy keys
> that only take effect once the policy engine re-reads them.

---

## 4. `cis-windows11-home-part4.reg` and the optional files

Applies via: `reg import cis-windows11-home-part4.reg` (elevated).

Part 4 rewrites the remaining failed checks at the exact paths the SCA policy
reads. It is the stage that moves the score from 48% to 88%.

| Area | What it sets | Effect |
|------|--------------|--------|
| Kerberos | `SupportedEncryptionTypes=0x7FFFFFFC` under `Policies\System\Kerberos\Parameters` | AES128/AES256/future **plus RC4**; the check accepts this or `0x7FFFFFF8` |
| Firewall | Notifications off, logging path/size for all profiles, public profile ignores local rules | Full logging, stricter public profile |
| Network | Insecure guest logons off, peer networking off, bridge/ICS restrictions, RPC and spooler hardening | Smaller network attack surface |
| Credentials | Smart card removal lock, CredSSP remediation, protected credential delegation, SSP/AP load blocked | Harder credential theft |
| Telemetry | CEIP, handwriting data, feedback notifications, diagnostic limits, online tips, GameDVR | Less data leaving the machine |
| Defender | File hash computation, removable drive and email scanning, SmartScreen set to Block | No "run anyway" bypass |
| RDP / WinRM | Redirection blocked, SSL layer, idle and disconnect timeouts, digest/RunAs/shell off | Stricter remote management |
| Cleanup | Deletes `SpynetReporting` | Restores the value the check expects to be absent |

Two of the values part 4 writes are blocked by the operating system itself on
Windows 11 24H2 and later: `Dsh\AllowNewsAndInterests` and
`Windows Feeds\EnableFeeds`. The User Choice Protection Driver (`ucpd.sys`)
refuses those writes even when elevated, so the import reports access denied,
the values are never created, and `reg query` reports them as not found. Two
SCA checks fail as a result and cannot be passed through the registry on those
builds. See the README for the confirmation command.

`cis-windows11-home-part4-optional.reg` is separate because each setting changes
behaviour: printing, incoming RDP and file sharing can stop, the camera can be
disabled, sleep behaviour changes, feature updates are deferred 180 days, and
RC4 is dropped from the allowed Kerberos types. Read section 5 of
`part4-guide.md` before importing it. It does **not** touch UAC; the elevation
value lives in its own file.

`cis-windows11-home-elevation-lockdown.reg` holds one value,
`ConsentPromptBehaviorUser=0`, which makes Windows deny every elevation request
from a standard user automatically. No prompt appears and no password can be
entered. It sits in a separate file because it closes the ordinary route back
into an elevated session; import it only after reading the header and testing
recovery. Undo with `reg import rollback/rollback-elevation-lockdown.reg`, which
restores value `1` rather than deleting the value.

Import the optional file **after** the main file. Both write
`SupportedEncryptionTypes`, and the optional file's `0x7FFFFFF8` is the value
that should win.

Roll back both main and optional files with `reg import rollback-part4.reg`,
which deletes `SupportedEncryptionTypes` outright rather than restoring
`0x7FFFFFFC`.

---

## 5. `finish-hardening.ps1` (non-registry settings)

Run via: `powershell -ExecutionPolicy Bypass -File .\finish-hardening.ps1`
(elevated).

| Step | What it runs | Effect |
|------|--------------|--------|
| Password / lockout policy | `net accounts` once per setting: `/minpwlen:14`, `/maxpwage:365`, `/minpwage:1`, `/uniquepw:24`, `/lockoutthreshold:5`, `/lockoutduration:15`, `/lockoutwindow:15` | Min length 14, history 24, lockout after 5 tries for 15 min |
| SMBv1 removal | `Disable-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -NoRestart` | Removes SMBv1 feature (reboot required) |
| Guest account | Finds the account with RID 501, then `Disable-LocalUser` if it is still enabled | Guest login disabled |
| Firewall re-assert | `Set-NetFirewallProfile ... -Enabled True` | Belt-and-suspenders on top of the `.reg` |
| Defender preferences | `Set-MpPreference ...` | Sets Defender runtime preferences |

Each `net accounts` call is checked separately, so a failure names the setting
that did not apply. The script then exports the local security policy with
`secedit` and compares the numeric keys against the expected values, printing
OK or MISMATCH for each one. SMBv1 and the guest account are checked the same
way.

The Guest step does not use the name `guest`. It locates the account by its
relative identifier (RID 501), because `part4-extras.ps1 -RenameAccounts` renames
the account and a name-based lookup then fails on a machine where the account is
perfectly fine. The step prints the account's real name, skips cleanly when no
RID 501 account exists, and reads `Enabled` back after disabling rather than
trusting the call.

If any step fails or does not verify, the script prints INCOMPLETE and exits 1.
If the `secedit` export itself cannot run, the result is INCOMPLETE even though
the policy probably applied - see `backup-rollback-guide.md` for how to tell the
two cases apart.

---

## 6. `services-audit.ps1` (services + audit policy)

Run via: `powershell -ExecutionPolicy Bypass -File .\services-audit.ps1`
(elevated). Two jobs a `.reg` cannot do.

| Job | What it does | Effect |
|-----|--------------|--------|
| Disable services | Sets ~30 CIS-flagged services to `StartupType Disabled` (Xbox, Bluetooth, Remote Registry, WinRM, SSDP, UPnP, etc.) | Reduces attack surface |
| Audit policy | `auditpol /set` for ~27 subcategories (logon, account management, process creation, policy change, etc.) | Success/failure auditing on |

Safety: the risky services that break functionality - **Spooler** (printing),
**LanmanServer** (file sharing), **TermService** (RDP) - are **commented out**
in the script. Uncomment only if you intend to lose those features.

Before changing anything, the script writes a timestamped service snapshot to
`C:\backup\part3\services-before-<timestamp>.csv`. The list of services it
disables lives in `scripts/services-cis-list.ps1`, shared with the rollback.

> Disabling services and audit changes are not registry values. Roll them back
> with `rollback-services-audit.ps1`, which re-enables only the services in that
> list and restores the audit policy from the auditpol backup.

---

## 7. `part4-extras.ps1` (Defender and optional renames)

Run via: `powershell -ExecutionPolicy Bypass -File .\part4-extras.ps1`
(elevated).

| Job | What it does | Effect |
|-----|--------------|--------|
| Defender status | Lists registered AV products and current Defender state | Shows whether another AV owns protection |
| Real-time protection | `Set-MpPreference -DisableRealtimeMonitoring $false`, then reads the value back | Reports on, or explains why it stayed off |

When protection stays off, the script distinguishes Tamper Protection rejecting
the write from a third-party AV owning protection, because the fix differs.

If SecurityCenter2 reports no products at all, the script says so and notes that
this is not proof no antivirus is installed - Windows Security > Providers is
the authority. When a product other than Defender is registered, it names that
product and states that Defender real-time protection stays off by design while
it is the active provider. That is the expected state on such a machine, not a
hardening failure.

Both `Get-MpPreference` and `Get-MpComputerStatus` are guarded. If either cannot
be read - Defender service stopped, or a third-party AV blocking the query -
the script prints `UNKNOWN` and does not draw a conclusion, rather than ending
the run before the explanation appears. The script exits 1 when a check failed
or a read failed, and 0 when everything verified.

### `-RenameAccounts`

With `-RenameAccounts` the script handles the two built-in accounts, for checks
2.3.1.4 (administrator) and 2.3.1.5 (guest).

| RID | Default name | New name | New description |
|-----|--------------|----------|-----------------|
| `-500` | `Administrator` | `LocalAdmf3w0t` | `Local administrative account` |
| `-501` | `Guest` | `Visitor06s4d` | `Local guest account` |

Accounts are located **by RID**, not by name: the script filters `Get-LocalUser`
on the SID suffix `-500` or `-501`. This matters because the built-in accounts
may already have been renamed by hand, and a name-based lookup would then report
a failure on a machine that is correctly configured.

The rename and the description are two separate steps on purpose. Renaming alone
leaves the factory description in place - `Built-in account for guest access to
the computer/domain` - which identifies the account as reliably as the name it
was given. The description is what most rename guides omit, and what an
enumeration tool reads first. The CIS administrator remediation says the same
thing explicitly: change the default description for the local administrator.

The step is safe to re-run:

- Default name still present - it renames, then sets the description.
- Different name already in use - it prints `SKIP ... already renamed to <name>`
  and still sets the description, which fixes an earlier rename that left the
  factory text behind.
- No account with that RID - it warns and records a locate failure rather than
  reporting a failed rename.

Locate, rename and description failures are tracked separately, so the exit code
names the step that actually failed.

### What the two checks actually read

Neither rule inspects the built-in account by RID, so the rename is only part of
the story.

- **Administrator (2.3.1.4).** The rule runs `net user` with no arguments, which
  lists every local account, and passes only when that listing contains none of
  the strings it matches: `Admin`, `Администратор`, `Amministratore`, `Beheerder`,
  `Järjestelmänvalvoja`, `Správce`, `Rendszergazda`, `Yönetici`, `Διαχειριστής`,
  `管理者`, `管理员`, `系統管理員`, `관리자`, `مسؤول`, `מנהל`, `ผู้ดูแลระบบ`. It is a
  substring search across all names. `LocalAdm01` passes because `Adm` is not
  `Admin`; `SysAdmin` or `LocalAdmin` would fail it.
- **Guest (2.3.1.5).** The rule queries `Win32_UserAccount` for the local account
  whose SID ends in `-501` and passes when that account is **disabled**. The name
  is not tested at all.

So a machine can satisfy the guest check with any name provided the account is
disabled, and satisfies the administrator check only by avoiding `Admin` as a
substring in every account name. The description is not scored by either rule,
but it is worth setting anyway: leaving `Built-in account for guest access to the
computer/domain` in place identifies the account as clearly as the name did.

---

## 8. `backup-before-part3.ps1` (run before part 3)

Run via: `powershell -ExecutionPolicy Bypass -File .\backup-before-part3.ps1`
(elevated), before importing part 3 and before running `services-audit.ps1`.

| Job | What it does |
|-----|--------------|
| Registry exports | Exports the ~21 keys part 3 touches into `C:\backup\part3\`, checking each file exists and is non-empty |
| Service snapshot | Writes a timestamped `services-before-<timestamp>.csv`, and creates `services-before.csv` only if it is absent |
| Audit policy | `auditpol /backup` into `C:\backup\part3\audit-before.csv` |

It prints OK or FAILED per key, a summary table, and exits 1 if any export is
missing. A missing key often means the key does not exist on that build, which
is harmless; read the FAILED lines before applying part 3.

An existing `services-before.csv` is never overwritten, because a snapshot taken
after hardening would record disabled services and the rollback would then
restore them to Disabled.

---

## 9. Rollback scripts

| File | Undoes |
|------|--------|
| `rollback-cis-windows11.reg` | Parts 1 and 2 |
| `rollback-part3.reg` | Part 3 |
| `rollback-part4.reg` | Part 4, main and optional |
| `rollback-elevation-lockdown.reg` | The optional elevation lockdown (restores value `1`) |
| `rollback-finish-hardening.ps1` | Password policy, SMBv1, guest account |
| `rollback-services-audit.ps1` | Service startup types and audit policy |

Rollback files delete the values the forward file added. They do not restore
whatever was there before; for that, import the `reg export` backups from
`C:\backup\`. Full sequence in `backup-rollback-guide.md`.

`rollback-elevation-lockdown.reg` is the exception to that pattern: it writes
`ConsentPromptBehaviorUser=1` instead of deleting the value, so the standard-user
credential prompt returns without waiting for a reboot.

---

## Apply order

1. `reg import cis-windows11-home.reg`
2. `reg import cis-windows11-home-part2.reg`
3. `reg import cis-windows11-home-part3.reg`
4. `powershell -ExecutionPolicy Bypass -File .\finish-hardening.ps1`
5. `powershell -ExecutionPolicy Bypass -File .\services-audit.ps1`
6. `reg import cis-windows11-home-part4.reg`
7. Optional: `reg import cis-windows11-home-part4-optional.reg`
8. `powershell -ExecutionPolicy Bypass -File .\part4-extras.ps1`
9. `gpupdate /force`
10. Reboot.
11. Test printing, USB/AutoPlay, login, remote access, file sharing.

Run `backup-before-part3.ps1` before step 3, and check that you can still sign
in and elevate before rebooting. `cis-windows11-home-elevation-lockdown.reg` is
not part of this sequence; import it separately, only if you want standard-user
elevation denied.

---

## Things to watch

- **SMBv1 removal** can break old printers, NAS drives, and scanners.
- **Password policy** affects every user at next login; lockout is 5 tries.
- **Service disabling** breaks functionality tied to that service; the risky
  ones are commented out by default.
- **Part 3 policy keys** need a reboot / `gpupdate` before they take effect.
- **Tamper Protection** may block the Defender steps in `finish-hardening.ps1`
  and `part4-extras.ps1`; the policy keys in the `.reg` still apply.
- **A third-party antivirus** registered with Security Center keeps Defender's
  real-time protection off by design. The Defender checks will not pass on such
  a machine, and `part4-extras.ps1` reports this rather than treating it as a
  failure.
- **Kerberos** is left at `0x7FFFFFFC` by the main part 4 file, so RC4 stays
  available and the check still passes. The optional file tightens it to
  `0x7FFFFFF8`, which can stop RC4-only devices from authenticating.
- **The elevation lockdown file** stops standard users elevating at all. It
  gains one check and costs the credential prompt, so import it deliberately and
  keep `rollback-elevation-lockdown.reg` to hand.
- **The two widgets values** in part 4 cannot be written on Windows 11 24H2 and
  later, because `ucpd.sys` blocks them. The import reports access denied and
  `reg query` says not found; that is the operating system, not a bad file.
- **Account names containing `Admin`** fail the administrator rename check even
  after the built-in account is renamed, because the rule greps every account
  name. Rename the offending account, or accept one failed check.

Each change is reversible with the matching rollback file - see
`backup-rollback-guide.md`.
