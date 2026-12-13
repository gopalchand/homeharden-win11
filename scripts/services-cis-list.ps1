<#
  services-cis-list.ps1
  Single source of truth for the services that services-audit.ps1 disables.
  Dot-sourced by scripts/services-audit.ps1 and rollback/rollback-services-audit.ps1.
  Add or remove names here only; both scripts pick the change up.
#>
$safeDisable = @(
    'BTAGService','bthserv','MapsBroker','lfsvc','lltdsvc','MSiSCSI',
    'PNRPsvc','p2psvc','p2pimsvc','PNRPAutoReg','wercplsupport','RasAuto',
    'SessionEnv','UmRdpService','RpcLocator','RemoteRegistry','RemoteAccess',
    'SSDPSRV','upnphost','WerSvc','Wecsvc','icssvc','WpnService',
    'PushToInstall','WinRM','XboxGipSvc','XblAuthManager','XblGameSave','XboxNetApiSvc','Browser'
)
