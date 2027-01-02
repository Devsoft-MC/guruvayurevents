# Contabo PostgreSQL recovery · 31 December 2026

At 12:23 UTC PostgreSQL 18.7 completed automatic crash recovery on the existing
`guruvayurevents_postgres-data` volume. The server skipped initialization.
The API's local readiness check changed from HTTP 503 to 200. Liveness stayed
at 200. Both checks passed again after backup testing. No migration, seed or
application deployment ran.

## Interruption and restart policy

Docker recorded exit 255 on 30 December at 09:52 UTC. The host booted at
10:51 UTC. PostgreSQL reported an unclean shutdown. The original cause is
unknown. The database had no automatic restart policy. The running container
and repository Compose file now use `unless-stopped`, matching the API and web
services. The container start time remained unchanged during the policy update.
The deployed Compose file was not edited. Use the updated repository file for
future recreations. No reboot test was performed.

## Backup evidence

The root-only directory on the same VPS is
`/var/backups/guruvayurevents/recovery-20261231T122238Z-GHmUhf`.
No earlier project backup was identified in the checked locations.

- Before startup, the volume was unused by running containers. The cold archive
  `pgdata.tar.gz` passed gzip integrity and tar comparison against the stopped
  volume. It preserves the pre-recovery state. A physical restore remains untested.
- After startup, `database.dump` restored with error checking into an isolated
  PostgreSQL 18.7 container using temporary memory storage. Both archives passed
  the checks in `SHA256SUMS`. Ownership and grants were excluded from the
  restore rehearsal. The restored catalog and row counts matched. The only
  schema export differences were array versus element casts to text in
  `chk_allocation_status`, `chk_unit_availability_status` and
  `ex_accommodation_unit_no_overlap`. The allowed values and predicates agreed.

## Live comparison

A read-only repeatable-read count found zero rows across all 120 public tables,
consistent with the [30 December assessment](validation-report.md). There was
no public EF migration history table. Both plpgsql and btree_gist were present.
The catalog contained 947 columns, 120 primary keys, 172 foreign keys, 34 checks,
24 unique constraints, 303 not-null constraints, one exclusion constraint and
173 valid indexes with none invalid.

The live schema-only export without owners or ACLs and [schema.sql](schema.sql)
shared SHA-256 `3cbef50c964cc282c24accb6b950397b63c34ead582e4cc1dc37e58e1c7be32f`
after removing randomized pg_dump restrict and unrestrict lines.

The database bootstrap role has superuser privileges. Verify the API identity
and provision least-privilege access before business writes. Arrange monitored
off-server backups and test recovery with representative data. These checks
cannot establish populated booking behavior or recoverability after VPS loss.
