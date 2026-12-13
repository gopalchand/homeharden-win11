<#
  part4-extras.ps1
  Handles the remaining failed checks that a .reg cannot fix:
    - Defender real-time protection (diagnose, then enable if allowed)
    - Optional: rename built-in Administrator / Guest accounts (-RenameAccounts)
  Run elevated.
#>
param([switch]$RenameAccounts)

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "Run as Administrator."; exit 1
}

Write-Host "== Registered antivirus products ==" -ForegroundColor Cyan
Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct | Select-Object displayName, productState

Write-Host "`n== Defender status before ==" -ForegroundColor Cyan
Get-MpComputerStatus | Select-Object AntivirusEnabled, RealTimeProtectionEnabled, IsTamperProtected, AMRunningMode

Write-Host "`n== Attempting to enable real-time protection ==" -ForegroundColor Cyan
try {
    Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction Stop
} catch { Write-Warning "Set-MpPreference failed: $_" }
Start-Sleep -Seconds 3
Get-MpComputerStatus | Select-Object RealTimeProtectionEnabled
Write-Host "If this is still False: another AV owns protection, or turn real-time protection on in Windows Security > Virus & threat protection."

if ($RenameAccounts) {
    Write-Host "`n== Renaming built-in accounts ==" -ForegroundColor Cyan
    try { Rename-LocalUser -Name 'Administrator' -NewName 'LocalAdmf3w0t' -ErrorAction Stop; Write-Host "  Administrator -> LocalAdmf3w0t" } catch { Write-Warning "  Administrator: $_" }
    try { Rename-LocalUser -Name 'Guest' -NewName 'Visitor06s4d' -ErrorAction Stop; Write-Host "  Guest -> Visitor06s4d" } catch { Write-Warning "  Guest: $_" }
    Write-Host "  Note: any account name containing 'admin' or 'guest' still matches the check."
}

Write-Host "`nDone." -ForegroundColor Green