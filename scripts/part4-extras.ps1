<#
  part4-extras.ps1
  Handles the remaining failed checks that a .reg cannot fix:
    - Defender real-time protection (diagnose, then enable if allowed)
    - Optional: rename built-in Administrator / Guest accounts and clear their
      descriptions (-RenameAccounts)
  Run elevated.
#>
param([switch]$RenameAccounts)

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "Run this script as Administrator."; exit 1
}

$failures = New-Object System.Collections.Generic.List[string]

# Format-Table output is buffered until the pipeline ends, which makes tables
# appear under the wrong heading when mixed with Write-Host. Every table here
# goes through Out-Host so it prints where it is written.
Write-Host "== Registered antivirus products ==" -ForegroundColor Cyan
$avProducts = @()
try {
    $avProducts = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction Stop)
} catch {
    Write-Warning "  Could not query SecurityCenter2: $_"
}

if ($avProducts.Count -eq 0) {
    Write-Host "  None reported by SecurityCenter2." -ForegroundColor Yellow
    Write-Host "  This is not proof that no antivirus is installed; check Windows Security > Providers." -ForegroundColor DarkGray
} else {
    $avProducts | Select-Object displayName, productState | Format-Table | Out-Host
    $thirdParty = @($avProducts | Where-Object { $_.displayName -notmatch 'Defender' })
    if ($thirdParty.Count -gt 0) {
        Write-Host ("  Third-party AV registered: {0}" -f (($thirdParty | ForEach-Object { $_.displayName }) -join ', ')) -ForegroundColor Yellow
        Write-Host "  While one of these is the active provider, Defender real-time protection stays off by design." -ForegroundColor DarkGray
    }
}

Write-Host "`n== Defender status before ==" -ForegroundColor Cyan
try {
    Get-MpComputerStatus -ErrorAction Stop |
        Select-Object AntivirusEnabled, RealTimeProtectionEnabled, IsTamperProtected, AMRunningMode |
        Format-Table | Out-Host
} catch {
    Write-Warning "  Get-MpComputerStatus failed: $_"
    $failures.Add("Read Defender status")
}

Write-Host "`n== Attempting to enable real-time protection ==" -ForegroundColor Cyan
try {
    Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction Stop
} catch { Write-Warning "Set-MpPreference failed: $_" }
Start-Sleep -Seconds 3

$mp = $null
$status = $null
try { $mp = Get-MpPreference -ErrorAction Stop } catch {
    Write-Warning "  Get-MpPreference failed: $_"
    $failures.Add("Read Defender preferences")
}
try { $status = Get-MpComputerStatus -ErrorAction Stop } catch {
    Write-Warning "  Get-MpComputerStatus failed: $_"
    $failures.Add("Read Defender status")
}

if ($null -eq $mp -or $null -eq $status) {
    Write-Host "  UNKNOWN  Defender state could not be read; no conclusion drawn." -ForegroundColor Yellow
} elseif (-not $mp.DisableRealtimeMonitoring -and $status.RealTimeProtectionEnabled) {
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
    # Accounts are located by RID, not by name, so this is safe to re-run after a
    # manual rename. Renaming alone is not enough: the factory description still
    # reads "Built-in account for ...", which identifies the account as surely as
    # the name does. Both descriptions are replaced as part of the same step.
    $targets = @(
        @{ Rid = '-500'; Default = 'Administrator'; New = 'LocalAdmf3w0t'; Desc = 'Local administrative account' },
        @{ Rid = '-501'; Default = 'Guest';         New = 'Visitor06s4d';  Desc = 'Local guest account' }
    )
    foreach ($t in $targets) {
        $acct = Get-LocalUser -ErrorAction SilentlyContinue | Where-Object { $_.SID.Value -like "*$($t.Rid)" }
        if (-not $acct) {
            Write-Warning "  No account with RID $($t.Rid) was found."
            $failures.Add("Locate RID $($t.Rid)")
            continue
        }

        if ($acct.Name -eq $t.Default) {
            try {
                Rename-LocalUser -Name $t.Default -NewName $t.New -ErrorAction Stop
                Write-Host "  OK      $($t.Default) -> $($t.New)" -ForegroundColor Green
                $acct = Get-LocalUser -Name $t.New -ErrorAction Stop
            } catch {
                Write-Warning "  $($t.Default): $_"
                $failures.Add("Rename $($t.Default)")
            }
        } else {
            Write-Host "  SKIP    RID $($t.Rid) is already renamed to $($acct.Name)" -ForegroundColor DarkGray
        }

        try {
            Set-LocalUser -Name $acct.Name -Description $t.Desc -ErrorAction Stop
            Write-Host "  OK      description set: $($t.Desc)" -ForegroundColor Green
        } catch {
            Write-Warning "  $($acct.Name) description: $_"
            $failures.Add("Description for $($acct.Name)")
        }
    }
    Write-Host "  Note: the check looks for the default account name, so any name other than" -ForegroundColor DarkGray
    Write-Host "  'Administrator' or 'Guest' satisfies it. The description is not scored, but" -ForegroundColor DarkGray
    Write-Host "  leaving the factory text in place defeats the purpose of the rename." -ForegroundColor DarkGray
}

if ($failures.Count -gt 0) {
    Write-Host "`nINCOMPLETE: $($failures.Count) read or step failed." -ForegroundColor Red
    $failures | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    exit 1
}

Write-Host "`nDone." -ForegroundColor Green
exit 0
