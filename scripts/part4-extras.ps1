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

$mp = Get-MpPreference
$status = Get-MpComputerStatus
if (-not $mp.DisableRealtimeMonitoring -and $status.RealTimeProtectionEnabled) {
    Write-Host "  OK      Real-time protection is on." -ForegroundColor Green
} else {
    Write-Host "  STILL OFF  DisableRealtimeMonitoring=$($mp.DisableRealtimeMonitoring), RealTimeProtectionEnabled=$($status.RealTimeProtectionEnabled)" -ForegroundColor Red
    if ($status.IsTamperProtected) {
        Write-Host "  Tamper Protection is on, which can reject this change. Turn it off temporarily, or enable protection in Windows Security." -ForegroundColor Yellow
    }
    Write-Host "  If another AV owns protection, this setting does not apply to Defender at all." -ForegroundColor Yellow
    Write-Host "  Turn real-time protection on in Windows Security > Virus & threat protection." -ForegroundColor Yellow
}

if ($RenameAccounts) {
    Write-Host "`n== Renaming built-in accounts ==" -ForegroundColor Cyan
    $renames = @(
        @{ Old='Administrator'; New='LocalAdmf3w0t' },
        @{ Old='Guest';         New='Visitor06s4d' }
    )
    foreach ($r in $renames) {
        try {
            Rename-LocalUser -Name $r.Old -NewName $r.New -ErrorAction Stop
        } catch { Write-Warning "  $($r.Old): $_" }
        if (Get-LocalUser -Name $r.New -ErrorAction SilentlyContinue) {
            Write-Host "  OK      $($r.Old) -> $($r.New)" -ForegroundColor Green
        } else {
            Write-Host "  FAILED  $($r.Old) was not renamed to $($r.New)" -ForegroundColor Red
        }
    }
    Write-Host "  Note: any account name containing 'admin' or 'guest' still matches the check."
}

Write-Host "`nDone." -ForegroundColor Green
