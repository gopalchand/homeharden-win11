<#
  backup-before-part3.ps1
  Run elevated BEFORE applying part3.reg and services-audit.ps1.
  Exports the new registry keys, saves service startup types, and backs up audit policy.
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
  "search"     = "HKLM\SOFTWARE\Policies\Microsoft\Windows\Search"
  "system"     = "HKLM\SOFTWARE\Policies\Microsoft\Windows\System"
  "onedrive"   = "HKLM\SOFTWARE\Policies\Microsoft\Windows\OneDrive"
  "lltd"       = "HKLM\SOFTWARE\Policies\Microsoft\Windows\LLTD"
}
foreach ($n in $keys.Keys) {
    reg export $keys[$n] "$bk\$n.reg" /y 2>$null | Out-Null
    Write-Host "  Exported $n"
}

Write-Host "`n== Saving service startup types ==" -ForegroundColor Cyan
Get-Service | Select-Object Name, Status, StartType |
    Export-Csv "$bk\services-before.csv" -NoTypeInformation
Write-Host "  Saved to $bk\services-before.csv"

Write-Host "`n== Backing up audit policy ==" -ForegroundColor Cyan
auditpol /backup /file:"$bk\audit-before.csv" | Out-Null
Write-Host "  Saved to $bk\audit-before.csv"

Write-Host "`nBackup complete: $bk" -ForegroundColor Green