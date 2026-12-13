# policy/

The Wazuh SCA policy used to score this kit (`windows-home-11.yml`, policy ID
`win11_home`).

This directory is licensed under GPL-2.0 (see the `LICENSE` file here), not under the MIT
licence that covers the rest of the repository.

## Why the YML is not included here

The policy is a modified copy of Wazuh's own CIS Microsoft Windows 11 SCA policy. That policy
text is derived from CIS Benchmark content, which CIS licenses under Creative Commons
Attribution-NonCommercial-ShareAlike. Redistributing a modified copy raises licensing questions
that this project does not want to answer for every user, so the YML is deliberately not
published in this repository.

Instead, you generate it yourself from the copy that already ships with your Wazuh install. The
process keeps Wazuh's GPL-2.0 licence header intact.

## Getting the source policy

Wazuh ships the Windows 11 SCA policy in its ruleset. The file is named
`cis_win11_enterprise.yml`. Common locations:

- **Windows agent:** `C:\Program Files (x86)\ossec-agent\ruleset\sca\windows\cis_win11_enterprise.yml`
- **Linux agent:** `/var/ossec/ruleset/sca/windows/cis_win11_enterprise.yml`
- **Manager:** `/var/ossec/ruleset/sca/windows/cis_win11_enterprise.yml`

Paths vary by version and install method. If it is not there, search your Wazuh directory for the
filename, or take the file from the matching release in the Wazuh source repository under
`ruleset/sca/windows/`.

## Generating the Home policy

The `tools/rebrand_windowshome.py` script rewrites the policy ID and file name, disables the
checks that a standalone Home machine cannot satisfy, and -- importantly -- keeps every comment,
including the GPL-2.0 header at the top of the file.

```
pip install ruamel.yaml
python tools/rebrand_windowshome.py cis_win11_enterprise.yml windows-home-11.yml
```

Then import `windows-home-11.yml` as a custom SCA policy in the Wazuh dashboard or manager, and
run a scan.

## Licence reminder

If you redistribute the generated file, keep the GPL-2.0 header that the script preserves, and be
aware of the CIS terms on the underlying benchmark text.
