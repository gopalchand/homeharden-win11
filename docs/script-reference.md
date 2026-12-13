# EXPERIMENTAL: CIS Windows 11 Home Hardening - Script Reference

Please read the README first.

This document explains what each hardening file does, setting by setting.
Read it before applying anything so you know exactly what will change.

File groups:

- `cis-windows11-home.reg` - part 1, core security
- `cis-windows11-home-part2.reg` - part 2, privacy + machine-wide extras
- `cis-windows11-home-part3.reg` - part 3, LSA / network / MSS / firewall logging / event logs
- `finish-hardening.ps1` - settings that cannot be done via the registry
- `services-audit.ps1` - service disabling + audit policy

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
| Kerberos | `SupportedEncryptionTypes=0x7FFFFFF8` | AES128/AES256/future encryption |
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

## 4. `finish-hardening.ps1` (non-registry settings)

Run via: `powershell -ExecutionPolicy Bypass -File .\finish-hardening.ps1`
(elevated).

| Step | Command it runs | Effect |
|------|-----------------|--------|
| Password / lockout policy | `net accounts /minpwlen:14 /maxpwage:365 /minpwage:1 /uniquepw:24 /lockoutthreshold:5 /lockoutduration:15 /lockoutwindow:15` | Min length 14, history 24, lockout after 5 tries for 15 min |
| SMBv1 removal | `Disable-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -NoRestart` | Removes SMBv1 feature (reboot required) |
| Guest account | `net user guest /active:no` | Guest login disabled |
| Firewall re-assert | `Set-NetFirewallProfile ... -Enabled True` | Belt-and-suspenders on top of the .reg |
| Defender preferences | `Set-MpPreference ...` | Sets Defender runtime preferences |

Ends with a verification block that prints the current state of each item.

---

## 5. `services-audit.ps1` (services + audit policy)

Run via: `powershell -ExecutionPolicy Bypass -File .\services-audit.ps1`
(elevated). Two jobs a `.reg` cannot do.

| Job | What it does | Effect |
|-----|--------------|--------|
| Disable services | Sets ~30 CIS-flagged services to `StartupType Disabled` (Xbox, Bluetooth, Remote Registry, WinRM, SSDP, UPnP, etc.) | Reduces attack surface |
| Audit policy | `auditpol /set` for ~27 subcategories (logon, account management, process creation, policy change, etc.) | Success/failure auditing on |

Safety: the risky services that break functionality - **Spooler** (printing),
**LanmanServer** (file sharing), **TermService** (RDP) - are **commented out**
in the script. Uncomment only if you intend to lose those features.

> Disabling services and audit changes are not registry values. Roll them back
> with `rollback-services-audit.ps1`, which restores startup types from the
> saved CSV and the audit policy from the auditpol backup.

---

## Apply order

1. `reg import cis-windows11-home.reg`
2. `reg import cis-windows11-home-part2.reg`
3. `reg import cis-windows11-home-part3.reg`
4. `powershell -ExecutionPolicy Bypass -File .\finish-hardening.ps1`
5. `powershell -ExecutionPolicy Bypass -File .\services-audit.ps1`
6. `gpupdate /force`
7. Reboot.
8. Test printing, USB/AutoPlay, login, remote access, file sharing.

---

## Things to watch

- **SMBv1 removal** can break old printers, NAS drives, and scanners.
- **Password policy** affects every user at next login; lockout is 5 tries.
- **Service disabling** breaks functionality tied to that service; the risky
  ones are commented out by default.
- **Part 3 policy keys** need a reboot / `gpupdate` before they take effect.
- **Tamper Protection** may block the Defender step in `finish-hardening.ps1`;
  the policy keys in the `.reg` still apply.

Each change is reversible with the matching rollback file - see
`backup-rollback-guide.md`.
