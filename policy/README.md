# policy/

The Wazuh SCA policy used to score this kit (`windows-home-11.yml`). This directory
is licensed under GPL-2.0 (see the `LICENSE` file here), not the MIT licence that
covers the rest of the repository.

## Why the YML is not included

The policy is a modified copy of Wazuh's own CIS Microsoft Windows 11 SCA policy.
That text is derived from CIS Benchmark content, which CIS licenses under Creative
Commons Attribution-NonCommercial-ShareAlike. Redistributing a modified copy raises
licensing questions this project does not want to answer for every user, so the YML
is deliberately not published here.

Instead you generate it yourself from the copy that already ships with Wazuh. The
process keeps Wazuh's GPL-2.0 header intact.

The root `.gitignore` enforces this: `policy/*.yml` is ignored, so a generated copy
left in the folder cannot be committed by accident, here or in a fork. If you intend
to publish a policy anyway, `git add -f` overrides it - read the licence section
below before you do.

Other generated or local files are ignored for the same reason: `checks-*.csv` scan
exports reproduce the failed-check list, and `*.log` and `backup/` are local scratch.

## Getting the source policy

Wazuh ships the Windows 11 SCA policy as `cis_win11_enterprise.yml`. Common
locations:

- Windows agent: `C:\Program Files (x86)\ossec-agent\ruleset\sca\windows\cis_win11_enterprise.yml`
- Linux agent: `/var/ossec/ruleset/sca/windows/cis_win11_enterprise.yml`
- Manager: `/var/ossec/ruleset/sca/windows/cis_win11_enterprise.yml`

Paths vary by version and install method. If the file is not there, search your
Wazuh directory for the filename, or take it from the matching release in the Wazuh
source repository under `ruleset/sca/windows/`.

## Generating the Home policy

`tools/rebrand_windowshome.py` rewrites the policy ID and file name, disables the
checks a standalone Home machine cannot satisfy, and keeps every comment, including
the GPL-2.0 header at the top of the file.

```
pip install ruamel.yaml
python tools/rebrand_windowshome.py cis_win11_enterprise.yml windows-home-11.yml
```

The output filename becomes the policy's `file:` value. If you rename the file
afterwards, update `file:` to match, or the policy may not load under the expected
name.

## Deploying and checking it

To distribute the policy from a manager:

```
sudo cp windows-home-11.yml /var/ossec/etc/shared/default/windows-home-11.yml
sudo chown wazuh:wazuh /var/ossec/etc/shared/default/windows-home-11.yml
sudo chmod 660 /var/ossec/etc/shared/default/windows-home-11.yml
```

Confirm the YAML parses before you load it. Use ruamel.yaml, the same parser the
rebrand script uses, so the check matches how the file is actually written:

```
python -c "from ruamel.yaml import YAML; YAML(typ='safe').load(open('windows-home-11.yml',encoding='utf-8'))" && echo "YAML OK"
```

Avoid validating with PyYAML's `safe_load`. It accepts only a single document and
will raise on files that are otherwise fine for Wazuh. The `encoding='utf-8'`
matters on Windows, where Python may otherwise open the file with the ANSI code
page.

Then import it as a custom SCA policy in the dashboard or manager and run a scan.

## Licence reminder

If you redistribute the generated file, keep the GPL-2.0 header the script
preserves, and review the CIS terms covering the underlying benchmark text.

CIS Benchmarks® is a registered trademark of the Center for Internet Security, Inc.
Microsoft and Windows are trademarks of the Microsoft group of companies. Wazuh is
a trademark of Wazuh, Inc. This project is not affiliated with, endorsed by, or
sponsored by any of these organisations.
