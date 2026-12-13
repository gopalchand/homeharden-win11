<#
  services-audit.ps1
  Disables CIS-flagged services (Start = 4) and sets audit policy.
  Run elevated. READ the warnings - some services break printing/file sharing/RDP.
#>

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "Run as Administrator."; exit 1
}

$safeDisable = @(
    'BTAGService','bthserv','MapsBroker','lfsvc','lltdsvc','MSiSCSI',
    'PNRPsvc','p2psvc','p2pimsvc','PNRPAutoReg','wercplsupport','RasAuto',
    'SessionEnv','UmRdpService','RpcLocator','RemoteRegistry','RemoteAccess',
    'SSDPSRV','upnphost','WerSvc','Wecsvc','icssvc','WpnService',
    'PushToInstall','WinRM','XboxGipSvc','XblAuthManager','XblGameSave','XboxNetApiSvc','Browser'
)
Write-Host "== Disabling CIS-flagged services ==" -ForegroundColor Cyan
foreach ($s in $safeDisable) {
    try {
        Stop-Service -Name $s -Force -ErrorAction SilentlyContinue
        Set-Service -Name $s -StartupType Disabled -ErrorAction Stop
        Write-Host "  Disabled: $s"
    } catch { Write-Warning "  Skipped $s : $_" }
}

Write-Host "`n== WARNING: these break functionality - only disable if you accept it ==" -ForegroundColor Yellow
Write-Host "  Spooler (printing), LanmanServer (file sharing), TermService (RDP)"
# Uncomment ONLY if you do not print / share / remote in:
# foreach ($s in 'Spooler','LanmanServer','TermService') {
#     Stop-Service -Name $s -Force -ErrorAction SilentlyContinue
#     Set-Service -Name $s -StartupType Disabled
# }

Write-Host "`n== Audit policy (auditpol) ==" -ForegroundColor Cyan
$audit = @{
    'Credential Validation'        = 'SuccessAndFailure'
    'Application Group Management' = 'SuccessAndFailure'
    'Security Group Management'    = 'Success'
    'User Account Management'      = 'SuccessAndFailure'
    'Plug and Play Events'         = 'Success'
    'Process Creation'             = 'Success'
    'Account Lockout'              = 'Failure'
    'Group Membership'             = 'Success'
    'Logoff'                       = 'Success'
    'Logon'                        = 'SuccessAndFailure'
    'Other Logon/Logoff Events'    = 'SuccessAndFailure'
    'Special Logon'                = 'Success'
    'Detailed File Share'          = 'Failure'
    'File Share'                   = 'SuccessAndFailure'
    'Other Object Access Events'   = 'SuccessAndFailure'
    'Removable Storage'            = 'SuccessAndFailure'
    'Audit Policy Change'          = 'Success'
    'Authentication Policy Change' = 'Success'
    'Authorization Policy Change'  = 'Success'
    'MPSSVC Rule-Level Policy Change' = 'SuccessAndFailure'
    'Other Policy Change Events'   = 'Failure'
    'Sensitive Privilege Use'      = 'SuccessAndFailure'
    'IPsec Driver'                 = 'SuccessAndFailure'
    'Other System Events'          = 'SuccessAndFailure'
    'Security State Change'        = 'Success'
    'Security System Extension'    = 'Success'
    'System Integrity'             = 'SuccessAndFailure'
}
$flags = @{ 'Success'='/success:enable /failure:disable'; 'Failure'='/success:disable /failure:enable'; 'SuccessAndFailure'='/success:enable /failure:enable' }
foreach ($k in $audit.Keys) {
    auditpol /set /subcategory:"$k" ($flags[$audit[$k]] -split ' ') | Out-Null
}
Write-Host "Audit policy applied."

Write-Host "`nDone. Reboot recommended." -ForegroundColor Green