# rollback/

One rollback file per apply stage, licensed under MIT (see the root `LICENSE`).

Rollback `.reg` files delete the values that were added. They do not restore your previous
values. For an exact restore, use the `reg export` backups taken before applying a stage.
