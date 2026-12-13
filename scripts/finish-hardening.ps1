<#
  finish-hardening.ps1
  Completes the CIS Windows 11 Home baseline for settings that CANNOT be
  applied via a .reg file: password/account policy, SMBv1 removal, guest account.
  Every policy step is checked, and the result is read back from the local
  security policy rather than assumed.
  Run in an elevated PowerShell on a PILOT machine first.
#>

# --- Require admin ---
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "Run this script as Administrator."
    exit 1
}

$failures = New-Object System.Collections.Generic.List[string]

function Set-AccountPolicy {
    param([string]$Label, [string[]]$Args)

    # net.exe can print an error and still return 0, so the text matters as
    # much as the exit code.
    $output = & net.exe accounts @Args 2>&1
    $code   = $LASTEXITCODE
    $text   = ($output | Out-String)

    $rejected = $text -match 'System error|one or more errors|parameter is incorrect|Access is denied'

    if ($code -eq 0 -and -not $rejected) {
        Write-Host ("  OK      {0}" -f $Label) -ForegroundColor Green
        return
    }

    $reason = if ($code -ne 0) { "net accounts exit $code" } else { "net reported an error" }
    Write-Host ("  FAILED  {0} ({1})" -f $Label, $reason) -ForegroundColor Red

    $detail = $text.Trim()
    if ($detail) {
        Write-Host ("          {0}" -f ($detail -replace "`r?`n", ' ')) -ForegroundColor DarkGray
    }

    $script:failures.Add("Account policy: $Label")
}

# Guest is RID 501. part4-extras.ps1 -RenameAccounts changes the name, so the
# account is resolved by RID and the old hard-coded `net user guest` is gone.
function Get-GuestAccount {
    $users = @(Get-LocalUser -ErrorAction SilentlyContinue)
    if ($users.Count -eq 0) { return $null }
    return $users | Where-Object { $_.SID.Value -like '*-501' } | Select-Object -First 1
}

Write-Host "== 1. Account / password policy ==" -ForegroundColor Cyan
Set-AccountPolicy -Label "Minimum password length = 14" -Args '/minpwlen:14'
Set-AccountPolicy -Label "Maximum password age = 365"   -Args '/maxpwage:365'
Set-AccountPolicy -Label "Minimum password age = 1"     -Args '/minpwage:1'
Set-AccountPolicy -Label "Password history = 24"        -Args '/uniquepw:24'
Set-AccountPolicy -Label "Lockout threshold = 5"        -Args '/lockoutthreshold:5'
Set-AccountPolicy -Label "Lockout duration = 15"        -Args '/lockoutduration:15'
Set-AccountPolicy -Label "Lockout window = 15"          -Args '/lockoutwindow:15'

Write-Host "`n== 2. Disable SMBv1 ==" -ForegroundColor Cyan
$smb1 = Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol
if ($smb1.State -ne 'Disabled') {
    Disable-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -NoRestart | Out-Null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "SMBv1 disable staged (reboot required)."
    } else {
        Write-Host "SMBv1 disable FAILED (exit $LASTEXITCODE)." -ForegroundColor Red
        $failures.Add("SMBv1 disable")
    }
} else {
    Write-Host "SMBv1 already disabled."
}

Write-Host "`n== 3. Disable Guest account ==" -ForegroundColor Cyan
$guest = Get-GuestAccount
if ($null -eq $guest) {
    Write-Host "  SKIP    Guest account (no RID 501 account present)" -ForegroundColor Yellow
} elseif (-not $guest.Enabled) {
    Write-Host ("  OK      Guest account already disabled ({0})" -f $guest.Name) -ForegroundColor Green
} else {
    try {
        Disable-LocalUser -Name $guest.Name -ErrorAction Stop
        $check = Get-LocalUser -Name $guest.Name
        if ($check.Enabled) {
            Write-Host ("  FAILED  Guest account ({0}) still enabled after Disable-LocalUser" -f $guest.Name) -ForegroundColor Red
            $failures.Add("Guest account disable")
        } else {
            Write-Host ("  OK      Guest account disabled ({0})" -f $guest.Name) -ForegroundColor Green
        }
    } catch {
        Write-Host ("  FAILED  Guest account ({0}): {1}" -f $guest.Name, $_.Exception.Message) -ForegroundColor Red
        $failures.Add("Guest account disable")
    }
}

Write-Host "`n== 4. Firewall enabled on all profiles ==" -ForegroundColor Cyan
Set-NetFirewallProfile -Profile Domain,Private,Public -Enabled True
Write-Host "  Applied."

Write-Host "`n== 5. Defender preferences ==" -ForegroundColor Cyan
try {
    Set-MpPreference -DisableRealtimeMonitoring $false
    Set-MpPreference -PUAProtection Enabled
    Set-MpPreference -MAPSReporting Advanced
    Set-MpPreference -SubmitSamplesConsent SendSafeSamples
    Write-Host "Defender preferences applied."
} catch {
    Write-Warning "Defender preference step failed: $_ (Tamper Protection may block this)"
    $failures.Add("Defender preferences")
}

Write-Host "`n== Verification ==" -ForegroundColor Cyan

# Password policy is read from the exported security policy, whose key names
# are language-independent, unlike the text that `net accounts` prints.
$inf = Join-Path $env:TEMP "fh-secpol.inf"
secedit /export /cfg $inf /quiet | Out-Null
$expect = [ordered]@{
    MinimumPasswordLength = 14
    MaximumPasswordAge    = 365
    MinimumPasswordAge    = 1
    PasswordHistorySize   = 24
    LockoutBadCount       = 5
    LockoutDuration       = 15
    ResetLockoutCount     = 15
}
if (Test-Path $inf) {
    $policy = @{}
    foreach ($line in Get-Content $inf) {
        if ($line -match '^\s*([A-Za-z]+)\s*=\s*(-?\d+)\s*$') {
            $policy[$Matches[1]] = [int]$Matches[2]
        }
    }
    Write-Host "--- Password policy ---"
    foreach ($k in $expect.Keys) {
        $want = $expect[$k]
        $got  = $policy[$k]
        if ($got -eq $want) {
            Write-Host ("  OK      {0} = {1}" -f $k, $got) -ForegroundColor Green
        } else {
            Write-Host ("  MISMATCH {0}: expected {1}, got {2}" -f $k, $want, $got) -ForegroundColor Red
            $failures.Add("Verify $k")
        }
    }
    Remove-Item $inf -ErrorAction SilentlyContinue
} else {
    Write-Warning "  Could not export the security policy; skipping password policy verification."
    $failures.Add("Export security policy")
}

Write-Host "--- SMBv1 state ---"
(Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol).State

Write-Host "--- Guest account ---"
$guestVerify = Get-GuestAccount
if ($null -eq $guestVerify) {
    Write-Host "  SKIP    no RID 501 account present" -ForegroundColor Yellow
} elseif ($guestVerify.Enabled) {
    Write-Host ("  MISMATCH {0} is still enabled" -f $guestVerify.Name) -ForegroundColor Red
    $failures.Add("Verify Guest account")
} else {
    Write-Host ("  OK      {0} disabled" -f $guestVerify.Name) -ForegroundColor Green
}

Write-Host "--- Firewall ---"
# Format-Table buffers until the pipeline ends, so tables print under the wrong
# heading when mixed with Write-Host. Out-Host keeps them in place.
Get-NetFirewallProfile | Select-Object Name, Enabled | Format-Table | Out-Host

Write-Host "--- Defender preferences ---"
$mp = $null
try {
    $mp = Get-MpPreference -ErrorAction Stop
} catch {
    Write-Warning "  Get-MpPreference failed: $_"
    $failures.Add("Read Defender preferences")
}
if ($null -ne $mp) {
    $mpChecks = [ordered]@{
        'DisableRealtimeMonitoring = False' = ($mp.DisableRealtimeMonitoring -eq $false)
        'PUAProtection = Enabled'           = ($mp.PUAProtection -eq 1 -or "$($mp.PUAProtection)" -eq 'Enabled')
        'MAPSReporting = Advanced'          = ($mp.MAPSReporting -eq 2 -or "$($mp.MAPSReporting)" -eq 'Advanced')
        'SubmitSamplesConsent = SendSafeSamples' = ($mp.SubmitSamplesConsent -eq 1 -or "$($mp.SubmitSamplesConsent)" -eq 'SendSafeSamples')
    }
    foreach ($k in $mpChecks.Keys) {
        if ($mpChecks[$k]) {
            Write-Host ("  OK      {0}" -f $k) -ForegroundColor Green
        } else {
            Write-Host ("  FAILED  {0} (not applied)" -f $k) -ForegroundColor Red
            $failures.Add("Defender: $k")
        }
    }
    Write-Host "  Note: Tamper Protection can silently reject these values."
}
try {
    Get-MpComputerStatus -ErrorAction Stop |
        Select-Object AntivirusEnabled, RealTimeProtectionEnabled, IsTamperProtected |
        Format-Table | Out-Host
} catch {
    Write-Warning "  Get-MpComputerStatus failed: $_"
    $failures.Add("Read Defender status")
}

if ($failures.Count -gt 0) {
    Write-Host "`nINCOMPLETE: $($failures.Count) step(s) failed or did not verify." -ForegroundColor Red
    $failures | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    Write-Host "`nDone with errors. Reboot to finalize SMBv1 and policy changes." -ForegroundColor Red
    exit 1
}

Write-Host "`nDone. Reboot to finalize SMBv1 and policy changes." -ForegroundColor Green
exit 0
