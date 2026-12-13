# reg/

Registry files for the hardening kit, licensed under MIT (see the root `LICENSE`).

| File | Contents |
|------|----------|
| `cis-windows11-home.reg` | Part 1: firewall, UAC, Defender, SMB signing, AutoPlay, SmartScreen, LSA |
| `cis-windows11-home-part2.reg` | Part 2: privacy settings and machine-wide screen lock |
| `cis-windows11-home-part3.reg` | Part 3: LSA/NTLM, TCP/IP, Winlogon, event logs |
| `cis-windows11-home-part4.reg` | Part 4: exact paths for the remaining failed checks |
| `cis-windows11-home-part4-optional.reg` | Part 4 settings that change behaviour (printing, RDP, camera, sleep) |
| `cis-windows11-home-elevation-lockdown.reg` | Optional, one value: denies all standard-user elevation |

Each file must start with the line `Windows Registry Editor Version 5.00`.

Import parts 1 to 4 in order. The optional file goes **after** the main part 4 file,
because both write `SupportedEncryptionTypes` and the last import wins.

The elevation lockdown file is deliberately not part of that sequence. It sets
`ConsentPromptBehaviorUser=0`, which leaves standard users with no way to elevate at
all, and it gains exactly one check. Read the warning inside the file before importing
it, and keep `rollback/rollback-elevation-lockdown.reg` to hand.
