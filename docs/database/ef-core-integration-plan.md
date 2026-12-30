# EF Core integration plan

## Local implementation status

The [context](../../src/GuruvayurEvents.Infrastructure/Persistence/FoundationDbContext.Generated.cs) maps the 120 tables in the assessed snapshot. EF Core 10.0.4 and Npgsql 10.0.3 generated the candidate model from a PostgreSQL 17.9 restore. The reviewed model explicitly selects public, preserves both composite alternate keys and 34 checks, and disables automatic foreign key index creation. PostgreSQL retains the GiST overlap exclusion, inventory functions and underlying unique constraints. EF represents most unique constraints as unique indexes. Review future changes to those objects against the original SQL.

The [baseline](../../src/GuruvayurEvents.Infrastructure/Persistence/Migrations) has empty Up and Down methods. Its script only creates migration history and records the initial version. The design-time factory uses no deployment connection. No migration runs at startup. The SQL snapshot remains necessary for provisioning fresh databases. Repeat the [isolated verification](../../tests/database/verify-ef.sh) on PostgreSQL 18 and check for deployed schema drift before requesting deployment approval.

## Decision for foundation review

Keep the existing PostgreSQL schema as the implementation baseline. The [draft ERD](../architecture/initial-erd.md) proposed UUIDs and separate schemas. All 120 primary keys in the snapshot are bigint identities in `public`. Preserve these keys and use application modules to separate responsibilities. Start with the existing `FoundationDbContext` for shared transactions.

## Implementation order

1. Restore [schema.sql](schema.sql) into an isolated PostgreSQL 18 database with `btree_gist`. Use a separate test connection. Never run the export against an existing deployment.
2. Generate candidate mappings from that copy. Use Fluent API configurations per table, explicit schema, column names, `long` keys, nullable properties, identity modes, defaults, precision and alternate keys. Preserve local timestamps as unspecified until the business timezone is confirmed. Use UTC for instants. Compare every mapping with the [dictionary](data-dictionary.md).
3. Start administration with read-only users, roles and permissions. The current user table lacks normalized login fields, security and concurrency stamps and lockout fields. Role assignments and tokens have surrogate keys. Evaluate custom Identity stores against reviewed extensions to the existing schema. Do not generate a second set of Identity tables. Require permission and vendor isolation tests before enabling writes.
4. Map vendor ownership and property catalog next. For booking commands lock the owning allocation, validate its state and dates, update inventory and record the transition within one transaction. A repeated release of a released allocation must have no effect. Define a durable request key for retries and consistent lock ordering for changes. Test duplicate requests, cancellations, partial failures and concurrent modifications.
5. Reconcile payment ownership and refunds as described in the [audit](relationship-audit.md). Test parallel refunds, duplicate posting and mismatched currencies before accepting financial writes.

## Migration baseline acceptance

Document proposed differences and obtain review before preparing migrations. Once the model matches, retain a model snapshot with empty baseline Up and Down operations for existing objects. Track functions, exclusion constraints and provider-specific features separately where EF cannot represent them. Inspect generated SQL on the disposable copy. Only approved migration history bookkeeping should change. Compare schema dumps before and after, require a clean model diff and verify a second run does nothing. Never call EnsureCreated or automatically migrate at startup. Deployment requires explicit approval and a tested recovery plan.
