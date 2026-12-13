<#
  rollback-services-audit.ps1
  Reverts everything services-audit.ps1 changed:
    - re-enables the services it disabled (restores original StartType from CSV)
    - restores the audit policy from the auditpol backup
  Requires the backups made by backup-before-part3.ps1 in C:\backup\part3.
  Run elevated.
#>

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "Run as Administrator."; exit 1
}

$bk = "C:\backup\part3"
$svcCsv   = Join-Path $bk "services-before.csv"
$auditCsv = Join-Path $bk "audit-before.csv"

Write-Host "== Restoring service startup types ==" -ForegroundColor Cyan
if (Test-Path $svcCsv) {
    $before = Import-Csv $svcCsv
    foreach ($row in $before) {
        try {
            $svc = Get-Service -Name $row.Name -ErrorAction Stop
            Set-Service -Name $row.Name -StartupType $row.StartType -ErrorAction Stop
            if ($row.Status -eq 'Running') { Start-Service -Name $row.Name -ErrorAction SilentlyContinue }
            Write-Host "  Restored: $($row.Name) -> $($row.StartType)"
        } catch { Write-Warning "  Skipped $($row.Name): $_" }
    }
} else {
    Write-Warning "  services-before.csv not found at $svcCsv - cannot restore service states."
}

Write-Host "`n== Restoring audit policy ==" -ForegroundColor Cyan
if (Test-Path $auditCsv) {
    auditpol /restore /file:"$auditCsv" | Out-Null
    Write-Host "  Audit policy restored from $auditCsv"
} else {
    Write-Warning "  audit-before.csv not found at $auditCsv - skipping audit restore."
}

Write-Host "`nDone. Reboot recommended." -ForegroundColor Green