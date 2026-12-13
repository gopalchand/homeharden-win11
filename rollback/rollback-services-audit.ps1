<#
  rollback-services-audit.ps1
  Reverts everything services-audit.ps1 changed:
    - re-enables only the services that script disables, restoring their
      original StartType from the snapshot
    - restores the audit policy from the auditpol backup
  Uses services-before.csv if present, otherwise the newest timestamped
  services-before-*.csv. Run elevated.
#>

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "Run as Administrator."; exit 1
}

# Same list the forward script uses, so only touched services are rewritten.
$listFile = Join-Path $PSScriptRoot '..\scripts\services-cis-list.ps1'
if (-not (Test-Path $listFile)) {
    Write-Error "scripts\services-cis-list.ps1 not found. Keep the repo layout intact, or copy it beside this script."
    exit 1
}
. $listFile

$bk = "C:\backup\part3"
$auditCsv = Join-Path $bk "audit-before.csv"

$legacy = Join-Path $bk "services-before.csv"
if (Test-Path $legacy) {
    $svcCsv = $legacy
} else {
    $newest = Get-ChildItem -Path $bk -Filter 'services-before-*.csv' -ErrorAction SilentlyContinue |
              Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $svcCsv = if ($newest) { $newest.FullName } else { $null }
}

Write-Host "== Restoring service startup types ==" -ForegroundColor Cyan
if ($svcCsv) {
    Write-Host "  Using snapshot: $svcCsv"
    $before  = Import-Csv $svcCsv
    $targets = $before | Where-Object { $safeDisable -contains $_.Name }

    if (-not $targets) {
        Write-Warning "  No services from the CIS list appear in the snapshot - nothing to restore."
    }

    foreach ($row in $targets) {
        try {
            Set-Service -Name $row.Name -StartupType $row.StartType -ErrorAction Stop
            if ($row.Status -eq 'Running') { Start-Service -Name $row.Name -ErrorAction SilentlyContinue }
            Write-Host "  Restored: $($row.Name) -> $($row.StartType)"
        } catch { Write-Warning "  Skipped $($row.Name): $_" }
    }
    Write-Host "  $($targets.Count) service(s) considered; all other rows left untouched."
} else {
    Write-Warning "  No service snapshot found in $bk - cannot restore service states."
}

Write-Host "`n== Restoring audit policy ==" -ForegroundColor Cyan
if (Test-Path $auditCsv) {
    auditpol /restore /file:"$auditCsv" | Out-Null
    Write-Host "  Audit policy restored from $auditCsv"
} else {
    Write-Warning "  audit-before.csv not found at $auditCsv - skipping audit restore."
}

Write-Host "`nDone. Reboot recommended." -ForegroundColor Green
