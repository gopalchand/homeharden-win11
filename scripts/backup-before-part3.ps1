<#
  backup-before-part3.ps1
  Run elevated BEFORE applying part3.reg and services-audit.ps1.
  Exports the new registry keys, saves service startup types, and backs up audit policy.
  Every export is verified; a missing file is reported, not assumed.
#>
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "Run as Administrator."; exit 1
}

$bk = "C:\backup\part3"
New-Item -ItemType Directory -Force -Path $bk | Out-Null

Write-Host "== Exporting registry keys touched by part 3 ==" -ForegroundColor Cyan
$keys = @{
  "lsa"        = "HKLM\SYSTEM\CurrentControlSet\Control\Lsa"
  "msv1_0"     = "HKLM\SYSTEM\CurrentControlSet\Control\Lsa\MSV1_0"
  "kerberos"   = "HKLM\SYSTEM\CurrentControlSet\Control\Lsa\Kerberos\Parameters"
  "pku2u"      = "HKLM\SYSTEM\CurrentControlSet\Control\Lsa\pku2u"
  "netlogon"   = "HKLM\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters"
  "lanmanserver" = "HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters"
  "lanmanworkstation" = "HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters"
  "sessionmgr" = "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager"
  "wdigest"    = "HKLM\SYSTEM\CurrentControlSet\Control\SecurityProviders\WDigest"
  "netbt"      = "HKLM\SYSTEM\CurrentControlSet\Services\NetBT\Parameters"
  "tcpip"      = "HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters"
  "tcpip6"     = "HKLM\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters"
  "winlogon"   = "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon"
  "policies-system" = "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System"
  "dnscache"   = "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient"
  "firewall"   = "HKLM\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy"
  "eventlog"   = "HKLM\SOFTWARE\Policies\Microsoft\Windows\EventLog"
  "search"     = "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search"
  "system"     = "HKLM\SOFTWARE\Policies\Microsoft\Windows\System"
  "onedrive"   = "HKLM\SOFTWARE\Policies\Microsoft\Windows\OneDrive"
  "lltd"       = "HKLM\SOFTWARE\Policies\Microsoft\Windows\LLTD"
}

$results = New-Object System.Collections.Generic.List[object]
foreach ($n in ($keys.Keys | Sort-Object)) {
    $file = Join-Path $bk "$n.reg"
    reg export $keys[$n] $file /y 2>$null | Out-Null
    $code = $LASTEXITCODE
    $item = Get-Item -LiteralPath $file -ErrorAction SilentlyContinue
    $exists = [bool]$item -and $item.Length -gt 0

    if ($exists -and $code -eq 0) {
        Write-Host ("  OK      {0,-20} {1,8} bytes" -f $n, $item.Length) -ForegroundColor Green
    } else {
        Write-Host ("  FAILED  {0,-20} {1}" -f $n, $keys[$n]) -ForegroundColor Red
    }

    $bytes = 0
    if ($item) { $bytes = $item.Length }

    $results.Add([pscustomobject]@{
        Name     = $n
        Key      = $keys[$n]
        File     = $file
        Exists   = $exists
        Bytes    = $bytes
        ExitCode = $code
    })
}

Write-Host "`n== Saving service startup types ==" -ForegroundColor Cyan
Get-Service | Select-Object Name, Status, StartType |
    Export-Csv "$bk\services-before.csv" -NoTypeInformation
Write-Host "  Saved to $bk\services-before.csv"

Write-Host "`n== Backing up audit policy ==" -ForegroundColor Cyan
auditpol /backup /file:"$bk\audit-before.csv" | Out-Null
if ($LASTEXITCODE -eq 0) {
    Write-Host "  Saved to $bk\audit-before.csv"
} else {
    Write-Host "  WARNING: auditpol exited with $LASTEXITCODE; audit policy not backed up." -ForegroundColor Red
}

Write-Host "`n== Export summary ==" -ForegroundColor Cyan
$results | Select-Object Name, Exists, Bytes, ExitCode | Format-Table -AutoSize

$failed = $results | Where-Object { -not $_.Exists -or $_.ExitCode -ne 0 }
if ($failed) {
    Write-Host "INCOMPLETE BACKUP: $($failed.Count) of $($results.Count) keys were not exported." -ForegroundColor Red
    Write-Host "A missing key usually means it does not exist on this build, which can be harmless." -ForegroundColor Yellow
    Write-Host "Check the FAILED lines above before applying part 3." -ForegroundColor Yellow
    Write-Host "`nBackup finished with errors: $bk" -ForegroundColor Red
    exit 1
}

Write-Host "`nBackup complete: $bk (all $($results.Count) keys exported)" -ForegroundColor Green
