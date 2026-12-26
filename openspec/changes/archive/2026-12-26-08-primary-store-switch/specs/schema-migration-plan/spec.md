## MODIFIED Requirements

### Requirement: The SwiftData schema stays frozen at V19 during the shared-database migration

From the start of the Kotlin Multiplatform migration until SwiftData is removed after 3.0.0, the migration plan SHALL keep V19 as its target, SHALL NOT add a new `VersionedSchema`, and SHALL NOT change the shape of any retained version. The legacy importer, the shadow-phase mirror writes, the rollback landing and the primary-store write-back all depend on the V19 shape. Until the write-back to SwiftData stops, values written to either store SHALL use only the enumeration cases and value formats that V19 and the 2.7.0 build can decode. A data-shape need that arises during the migration SHALL be implemented only in the shared database and only after the write-back to SwiftData has stopped, SHALL be recorded and deferred until then, and SHALL NOT be implemented in SwiftData.

#### Scenario: A new field is requested before the write-back stops

- **WHEN** a feature needs a new order field while the write-back to SwiftData is still active
- **THEN** no SwiftData schema version is added, no shared database migration is added, and the need is recorded for the shared database after the write-back stops

#### Scenario: Checking the migration plan during the migration

- **WHEN** `BuyLedgerMigrationPlan.schemas` is read at any commit of the migration feature branch
- **THEN** its last element is `BuyLedgerSchemaV19` and `SchemaShapeGuardTests` passes without any literal change
