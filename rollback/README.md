# rollback/

One rollback file per apply stage, licensed under MIT (see the root `LICENSE`).

| File | Undoes |
|------|--------|
| `rollback-cis-windows11.reg` | Parts 1 and 2 |
| `rollback-part3.reg` | Part 3 |
| `rollback-part4.reg` | Part 4, main and optional |
| `rollback-elevation-lockdown.reg` | The optional elevation lockdown |
| `rollback-finish-hardening.ps1` | Password policy, SMBv1, guest account |
| `rollback-services-audit.ps1` | Service startup types and audit policy |

Rollback `.reg` files delete the values that were added. They do not restore your previous
values. For an exact restore, use the `reg export` backups taken before applying a stage.

`rollback-elevation-lockdown.reg` is the one exception: it writes
`ConsentPromptBehaviorUser=1` instead of deleting the value, so the standard-user
credential prompt returns immediately. Deleting it would revert to the Windows default
of `3`, which also works, but `1` keeps the prompt on the secure desktop. Restoring this
value costs the single check the lockdown file was earning.
