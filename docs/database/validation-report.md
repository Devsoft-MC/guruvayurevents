# Phase 0 validation report

On 30 December 2026 at 05:48 UTC, a [read-only repeatable-read assessment](assessment.sql) of the Contabo PostgreSQL 18.7 database found 120 tables in public, including 23 accommodation tables. Exact counts returned zero rows in every table. No production writes or migrations were performed.

| Catalog item | Result |
|---|---|
| Columns | 947 |
| Identity columns | 120 bigint, 102 BY DEFAULT and 18 ALWAYS |
| Primary / foreign keys | 120 / 172 |
| Previously unclassified constraints | 303 NOT NULL |
| Other constraints | 34 CHECK, 24 UNIQUE and 1 exclusion |
| Indexes | 173 valid |
| Inventory functions | Reserve and release, both present |

All catalog constraints were marked validated. See the [dictionary](data-dictionary.md) and [relationship audit](relationship-audit.md). The [schema export](schema.sql) excludes data, owners and grants. It supports structural recovery only. A full disaster recovery exercise remains pending.

## Verification

- The .NET 10 Release build using SDK 11.0.100 and existing restored packages passed with zero warnings or errors. Both architecture tests passed.
- The deployed web and API liveness endpoints and API database readiness endpoint returned Healthy. The database container reported healthy. Docker was unavailable locally.
- The export restored 120 tables into a private temporary PostgreSQL 17.9 cluster. A missing night raised an error and rolled back the inventory change. Two sessions competing for the last rooms left zero availability and the second request failed as expected.
- Two identical releases succeeded after two equivalent reservations. The database cannot tell a retry from a second legitimate release. Enforce ownership and idempotency before enabling booking writes.

Run `bash tests/database/restore-and-test.sh` from the project root with PostgreSQL tools and btree_gist installed. It creates a new socket-only cluster, loads fixtures and stops the cluster on exit. The printed temporary directory retains the test database. Repeat on PostgreSQL 18 before deployment.

## Review decision

Proceed with read-only mapping on an isolated copy under the [integration plan](ef-core-integration-plan.md). Review Identity compatibility, nullable allocation fields, property consistency and payment ownership before enabling writes. Full application transaction tests remain pending.

## EF Core follow-up

The Release build and five tests passed with a local PostgreSQL 17.9 restore. The checks compared 947 columns including types, nullability and identity generation, matched 172 named foreign keys including ordered column pairs, and executed read queries for the mapped entities. The model snapshot has no pending changes. Two runs of the idempotent baseline script produced one migration history row and identical application schema dumps. The source tables were empty, so populated-data behavior remains unverified. No migration was applied on Contabo.
