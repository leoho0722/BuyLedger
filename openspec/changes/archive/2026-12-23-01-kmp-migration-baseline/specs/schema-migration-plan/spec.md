## ADDED Requirements

### Requirement: The SwiftData schema stays frozen at V19 during the shared-database migration

From the start of the Kotlin Multiplatform migration until SwiftData is removed after 3.0.0, the migration plan SHALL keep V19 as its target, SHALL NOT add a new `VersionedSchema`, and SHALL NOT change the shape of any retained version. The legacy importer, the shadow-phase mirror writes and the primary-store write-back all depend on the V19 shape. A data-shape need that arises during the migration SHALL be implemented only in the shared database after SQLite becomes the primary store, and SHALL NOT be implemented in SwiftData.

#### Scenario: A new field is requested before the primary-store switch

- **WHEN** a feature needs a new order field while SwiftData is still the primary store
- **THEN** no SwiftData schema version is added, and the need is recorded for the shared database instead

#### Scenario: Checking the migration plan during the migration

- **WHEN** `BuyLedgerMigrationPlan.schemas` is read at any commit of the migration feature branch
- **THEN** its last element is `BuyLedgerSchemaV19` and `SchemaShapeGuardTests` passes without any literal change
