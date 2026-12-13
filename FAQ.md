# FAQ

Questions that come up often about this project, its structure, and its results. If something here is
unclear or wrong, open an issue.

## About the project

### What is this?

A set of registry files, PowerShell scripts and a Wazuh SCA policy that harden a standalone
**Windows 11 Home** machine. Home edition has no Group Policy editor, so the usual approach — import
a GPO or a security baseline — is not available. Everything here is applied through `.reg` files and
PowerShell instead, and scored against a custom policy rather than a published one.

### Who is it for?

Someone running Windows 11 Home on a personal or small-office machine who wants a documented,
reversible baseline rather than a list of settings to apply by hand. It assumes you are comfortable
opening an elevated PowerShell window and reading what a script does before running it.

### Is this an official CIS product?

No. The settings are based on the CIS Windows 11 Benchmark, but this is a personal baseline. It is
not affiliated with, endorsed by or sponsored by CIS, Microsoft or Wazuh.

### Why not just use the CIS benchmark directly?

Because most of it assumes Pro or Enterprise. Group Policy, LAPS, BitLocker management and domain
membership are either unavailable or meaningless on a standalone Home machine. The policy here drops
those checks and scores what Home can actually do.

## Why the structure looks the way it does

### Why are there four parts instead of one file?

Because they were built in stages and each stage was tested before the next was written. Part 1
covers the core OS and network settings, part 2 the privacy and telemetry values, part 3 firewall and
logging, part 4 the remainder generated from what the scanner still reported as failed. Splitting
them means a failure is easy to isolate and a rollback is easy to target.

### Some values appear in more than one file. Is that a mistake?

Usually not. Later stages sometimes rewrite a value an earlier stage set, deliberately, because the
scanner wanted a different one or because an optional file is meant to override the default. Where it
matters, the documentation says so — the optional Part 4 file is the clearest example, and it must be
imported **after** the main Part 4 file.

### Part 4 looks machine-generated. Why?

It largely is. Part 4 was produced by working through the scanner's failed-check list, reading the
registry path each check expected, and writing the value it wanted. That is why it is long and
repetitive compared with parts 1 to 3. The repetition is the point: each entry maps to one check, and
removing one entry should fail exactly one check.

### Was this written by AI?

The registry files, scripts and documentation were drafted with the help of an AI assistant, then
reviewed, corrected and tested by the author on a real Windows 11 Home machine. That process shows in
the structure. Some sections were rewritten after testing contradicted the first draft, some values
were corrected after a check kept failing, and the documentation records those corrections rather
than presenting a clean first attempt. If a file looks like it was assembled in stages, that is
because it was — and the commit history and the "Lessons learned" section show where the earlier
versions were wrong.

This is also why the docs describe failures in detail instead of claiming a clean result. The two
environment-blocked checks and the account-name rule were discovered by running the thing, not by
reading about it.

### Why are there rollback files for some things but not others?

Every apply stage has a matching rollback that deletes the values it added. What rollback files do
*not* do is restore whatever was there before — they return the system to absence-of-value
behaviour. If you need your exact prior configuration back, use the `reg export` backups or a System
Restore point. The backup guide covers all three mechanisms.

## About Wazuh and scoring

### What is Wazuh?

Wazuh is an open-source security platform. Among other things it includes **SCA** — Security
Configuration Assessment — which reads a YAML file describing a set of checks, evaluates each one
against the machine, and reports pass, fail or not applicable. That YAML file is called a policy.

This project ships instructions for generating such a policy for Windows 11 Home. If you have never
used Wazuh, the short version is: it is the thing that produces the percentage in the results table.
You do not need it to apply the registry files, only to score them.

### Do I have to use Wazuh?

The registry files and scripts work on their own. Wazuh is only how the result was measured, and how
the failed-check list was produced in the first place.

Several other tools do configuration assessment, including commercial ones and free alternatives.
None is endorsed or recommended here, and this project has no relationship with any of them. If you
already use something else, the settings are the portable part — the scoring is replaceable.

### What does 88% actually mean?

It means 388 of the checks in *this project's* policy passed on the pilot machine. It does not mean
the machine is 88% secure, and it is not comparable with a CIS-CAT score. The policy has been revised
for Home edition, a check passes only when the exact registry path and value are present, and the
number is best read as a like-for-like comparison between stages of this kit.

### Why do the numbers differ from other people's?

Windows build, edition, installed software and the account names on the machine all change the
result. A machine on 23H2 will not match one on 24H2. A machine with a third-party antivirus
registered will report Defender checks differently. The figures here are from one machine and are
offered as a baseline, not a benchmark.

## Safety

### Will this break my PC?

It can break specific things. Printing, file sharing, OneDrive sync, older NAS drives and any device
that only speaks RC4-HMAC are the common casualties, and the "Settings that can bite" table lists
them. The greater risk is being locked out of elevation if you import the lockdown file without
understanding it.

### What should I do before running anything?

Create a System Restore point, run the backup script, and confirm after each stage that you can still
sign in *and* elevate. Both, not just one — an administrator account can hold an unelevated token,
and `whoami` will not tell you the difference.

### Can I undo it?

Yes. Rollback files exist for every apply stage, `reg export` backups restore the exact prior values,
and a System Restore point reverts more broadly. Roll back in reverse order if you applied several
stages.

### Does this replace Windows Update?

No. Hardening and patching are different things. Hardening closes configuration gaps — SMBv1 off,
NTLM restricted, firewall logging on — and does nothing about a missing security update. Keep
patching.

## Known limitations

### Why do two checks never pass?

The Widgets values are blocked by `ucpd.sys` on Windows 11 24H2 and later. The write is refused for
every process outside the driver's allow list, elevated or not, so no registry file can fix it.
Disabling the driver would work and is not recommended — it removes a protection Microsoft added on
purpose, to save two checks.

### Why does the administrator rename check fail when I renamed the account?

The check does not look at the built-in Administrator account. It reads every local account name and
passes only when none contains `Admin` in any of fifteen languages. Renaming the built-in account
does nothing while another account still carries the string.

### Why are some checks marked not applicable?

Because Home edition cannot satisfy them. Domain membership, LAPS and virtualisation-based security
checks do not apply to a standalone machine, and reporting them as failures would be misleading.

## Contributing and testing

### Can I test this?

Yes, please. The call for testers is [issue #15](https://github.com/gopalchand/homeharden-win11/issues/15).
Reports of breakage are more useful than confirmation that it worked, especially from machines on a
different Windows build.

### Can I use an AI model to review the code?

Yes. Running the scripts and the policy through a model and asking it to check registry paths, CIS
mappings and PowerShell logic is a genuinely useful second opinion, and it caught real mistakes
during development. It is not a substitute for running the kit on real hardware — a model cannot
tell you that printing broke on your laptop.

### How do I report a problem?

Open an issue with your Windows build (`winver`), whether you ran it elevated, the exact error or
check name, and a screenshot of the SCA result if you have one.

## Licensing

The registry files, scripts and documentation are MIT licensed. The Wazuh SCA policy in `policy/` is
GPL-2.0 because it derives from Wazuh's own policy content, which is itself derived from CIS
Benchmark text. CIS licenses its benchmarks under Creative Commons
Attribution-NonCommercial-ShareAlike — check those terms before reusing or redistributing the policy
text commercially.

---

Use at your own risk. Test on a non-critical machine first.
