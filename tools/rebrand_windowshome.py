#!/usr/bin/env python3
"""
rebrand_windowshome.py

Build a Home / standalone variant of Wazuh's CIS Microsoft Windows 11 SCA policy.

The point of this script is that it does NOT lose the source file's comments.
A plain yaml.safe_load() + yaml.safe_dump() round-trip throws every comment away --
including the GPL-2.0 licence header at the top of the Wazuh ruleset file, which
must be kept. This script uses ruamel.yaml in round-trip mode, which preserves
comments, blank lines and key order, and it also checks the licence header on the
way out and puts it back if a future ruamel version ever drops it.

Usage:
    pip install ruamel.yaml
    python rebrand_windowshome.py [SOURCE.yml] [OUTPUT.yml]

Defaults:
    SOURCE = cis_win11_enterprise.yml
    OUTPUT = cis_win11_home.yml
"""

import re
import sys
from pathlib import Path

try:
    from ruamel.yaml import YAML
except ImportError:
    sys.exit("ruamel.yaml is required:  pip install ruamel.yaml")

SRC = sys.argv[1] if len(sys.argv) > 1 else "cis_win11_enterprise.yml"
DST = sys.argv[2] if len(sys.argv) > 2 else "cis_win11_home.yml"

# Checks that do not apply to a standalone Home machine.
# Matched case-insensitively against each check's title.
DISABLE_PATTERNS = [
    r"domain member",                 # secure channel / machine account checks
    r"\bLAPS\b",                      # Windows LAPS
    r"local administrator password",
    r"password backup directory",
    r"BitLocker",                     # Home has device encryption only
    r"Hardened UNC Paths",            # NETLOGON / SYSVOL
    r"data recovery agent",
    r"recovery password is set",
    r"Active Directory",              # AD DS backup / recovery checks
]

compiled = [re.compile(p, re.IGNORECASE) for p in DISABLE_PATTERNS]


def leading_comment_block(text):
    """Return the run of comment/blank lines at the very top of a file."""
    block = []
    for line in text.splitlines():
        if line.strip() == "" or line.lstrip().startswith("#"):
            block.append(line)
        else:
            break
    return "\n".join(block).rstrip()


def main():
    src_path = Path(SRC)
    if not src_path.is_file():
        sys.exit(f"Source file not found: {SRC}")

    source_text = src_path.read_text(encoding="utf-8")
    header = leading_comment_block(source_text)

    # Round-trip mode: keeps comments, blank lines and ordering.
    yaml = YAML()
    yaml.preserve_quotes = True
    yaml.width = 4096

    doc = yaml.load(source_text)

    # Rebrand so it does not clash with the built-in policy.
    doc["policy"]["id"] = "cis_win11_home"
    doc["policy"]["file"] = DST
    doc["policy"]["name"] = "CIS Microsoft Windows 11 (Home / Standalone)"

    disabled = []
    for c in doc.get("checks", []):
        title = str(c.get("title", "")).strip()
        if any(p.search(title) for p in compiled):
            c["condition"] = "none"
            disabled.append((c.get("id"), title))

    # Write to a string first so the header can be checked before saving.
    from io import StringIO

    buf = StringIO()
    yaml.dump(doc, buf)
    out_text = buf.getvalue()

    # Safety net: if round-trip ever loses the leading comment block, put it back.
    if header and header not in out_text:
        out_text = header + "\n\n" + out_text.lstrip("\n")

    Path(DST).write_text(out_text, encoding="utf-8")

    total = len(doc.get("checks", []))
    print(f"Wrote {DST}  ({total} checks)")

    kept_gpl = "GNU General Public License" in out_text or "GPL" in out_text
    print(f"Licence header present in output: {kept_gpl}")
    if not kept_gpl:
        kept_gpl = "GNU" in out_text
        if not kept_gpl:
            print("  WARNING: no GPL text found in the output file. Check the source header.")
        else:
            print("  WARNING: GPL text found, but not the full header. Check the source header.")

    print(f"Disabled {len(disabled)} as not-applicable on Home:\n")
    for cid, title in disabled:
        print(f"  ID {cid}: {title}")


if __name__ == "__main__":
    main()
