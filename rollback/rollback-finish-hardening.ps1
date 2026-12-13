<#
  rollback-finish-hardening.ps1
  Reverts everything finish-hardening.ps1 changed:
    - account / password / lockout policy -> Windows defaults
    - SMBv1 -> re-enabled (only if you actually need it)
    - Guest account left disabled (re-enable manually if required)
  Run elevated on the affected machine, then reboot.
#>

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "Run this script as Administrator."
    exit 1
}

Write-Host "== 1. Reverting account / password policy to Windows defaults ==" -ForegroundColor Yellow
net accounts /minpwlen:0 /maxpwage:unlimited /minpwage:0 /uniquepw:0 /lockoutthreshold:0 /lockoutduration:0 /lockoutwindow:0

Write-Host "`n== 2. Re-enabling SMBv1 (only if a device needs it) ==" -ForegroundColor Yellow
$smb1 = Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol
if ($smb1.State -ne 'Enabled') {
    Enable-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -NoRestart
    Write-Host "SMBv1 re-enable staged (reboot required)."
} else {
    Write-Host "SMBv1 already enabled."
}

Write-Host "`n== 3. Guest account ==" -ForegroundColor Yellow
Write-Host "Left disabled (safer). Re-enable manually with:  net user guest /active:yes"

Write-Host "`n== Verification ==" -ForegroundColor Cyan
Write-Host "--- Account policy ---"
net accounts
Write-Host "--- SMBv1 state ---"
(Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol).State

Write-Host "`nReverted. Reboot to finalize policy + SMBv1 changes." -ForegroundColor Green