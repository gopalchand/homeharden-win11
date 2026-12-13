<#
  finish-hardening.ps1
  Completes the CIS Windows 11 Home baseline for settings that CANNOT be
  applied via a .reg file: password/account policy, SMBv1 removal, guest account.
  Run in an elevated PowerShell on a PILOT machine first.
#>

# --- Require admin ---
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "Run this script as Administrator."
    exit 1
}

Write-Host "== 1. Account / password policy ==" -ForegroundColor Cyan
net accounts /minpwlen:14 /maxpwage:365 /minpwage:1 /uniquepw:24 /lockoutthreshold:5 /lockoutduration:15 /lockoutwindow:15

Write-Host "`n== 2. Disable SMBv1 ==" -ForegroundColor Cyan
$smb1 = Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol
if ($smb1.State -ne 'Disabled') {
    Disable-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -NoRestart
    Write-Host "SMBv1 disable staged (reboot required)."
} else {
    Write-Host "SMBv1 already disabled."
}

Write-Host "`n== 3. Disable Guest account ==" -ForegroundColor Cyan
net user guest /active:no

Write-Host "`n== 4. Firewall enabled on all profiles ==" -ForegroundColor Cyan
Set-NetFirewallProfile -Profile Domain,Private,Public -Enabled True

Write-Host "`n== 5. Defender preferences ==" -ForegroundColor Cyan
try {
    Set-MpPreference -DisableRealtimeMonitoring $false
    Set-MpPreference -PUAProtection Enabled
    Set-MpPreference -MAPSReporting Advanced
    Set-MpPreference -SubmitSamplesConsent SendSafeSamples
    Write-Host "Defender preferences applied."
} catch {
    Write-Warning "Defender preference step failed: $_ (Tamper Protection may block this)"
}

Write-Host "`n== Verification ==" -ForegroundColor Cyan
Write-Host "--- Password policy ---"
net accounts
Write-Host "--- SMBv1 state ---"
(Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol).State
Write-Host "--- Guest account ---"
net user guest | Select-String "Account active"
Write-Host "--- Firewall ---"
Get-NetFirewallProfile | Select Name,Enabled
Write-Host "--- Defender ---"
Get-MpComputerStatus | Select AntivirusEnabled,RealTimeProtectionEnabled,IsTamperProtected

Write-Host "`nDone. Reboot to finalize SMBv1 and policy changes." -ForegroundColor Green