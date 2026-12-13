<#
  rollback-finish-hardening.ps1
  Reverts everything finish-hardening.ps1 changed:
    - account / password / lockout policy -> Windows defaults
    - points at the secedit backup for an exact prior-policy restore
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

Write-Host "`n== 4. Prior security policy (optional, exact restore) ==" -ForegroundColor Yellow
$secInf = 'C:\backup\security-before.inf'
if (Test-Path $secInf) {
    Write-Host "Found $secInf"
    Write-Host "Section 1 reset only password and lockout policy, and it reset them to Windows defaults,"
    Write-Host "not to this machine's previous values."
    Write-Host ""
    Write-Host "To restore the earlier security policy exactly, run:" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  secedit /configure /cfg `"$secInf`" /db C:\Windows\security\database\secedit.sdb /overwrite /areas SECURITYPOLICY" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Not run automatically. Confirm the path, run it yourself if you want it, then reboot."
} else {
    Write-Host "No $secInf found." -ForegroundColor Yellow
    Write-Host "Section 1 applied Windows defaults only. This machine's previous policy cannot be recovered from here."
    Write-Host "If you exported the policy to another location, run the same secedit command against that file."
}

Write-Host "`n== Verification ==" -ForegroundColor Cyan
Write-Host "--- Account policy ---"
net accounts
Write-Host "--- SMBv1 state ---"
(Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol).State

Write-Host "`nReverted. Reboot to finalize policy + SMBv1 changes." -ForegroundColor Green
