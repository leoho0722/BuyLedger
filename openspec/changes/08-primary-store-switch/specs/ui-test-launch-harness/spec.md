## RENAMED Requirements

- FROM: `### Requirement: UI test launches isolate migration files and do not import by default`
- TO: `### Requirement: UI test launches isolate migration files and use the primary store of the build`

## MODIFIED Requirements

### Requirement: UI test launches isolate migration files and use the primary store of the build

In UI test mode, the app SHALL place the shared database, the photo directory, the migration state and sequence files, the moved-aside directories and the cold backups in a migration directory owned by the UI test store, and SHALL NOT read or write the production locations of these files. An in-memory UI test store SHALL get a new migration directory on every launch, and resetting a file-based UI test store SHALL remove its migration directory. With an in-memory UI test store, the cold backup step SHALL be recorded as skipped.

In a build whose constant selects the shared database, a UI test launch SHALL complete the import from the seeded data and record the switch before the root screen appears, so that the app runs with the same primary store as the build under test. The launch argument `-BLUITestMigration` SHALL accept `switched`, which is the default; `notSwitched`, which completes the import and keeps SwiftData as the primary store with shared writes repeated; and `disabled`, which SHALL NOT start an import, a comparison or a shared write.

#### Scenario: Seeded orders appear with the shared database as primary

- **GIVEN** a build whose primary store is the shared database
- **WHEN** a UI test launches with the default seed profile and without a migration launch argument
- **THEN** the seeded orders appear in the order list, and the shared database in the migration directory contains them

#### Scenario: A test that needs the state before the switch

- **WHEN** a UI test launches with `-BLUITestMigration notSwitched`
- **THEN** the migration status screen reads completed before any interaction and shows SwiftData as the primary store, and the order counts of both stores are equal

#### Scenario: A launch without migration does not import

- **WHEN** the app launches in UI test mode with `-BLUITestMigration disabled`
- **THEN** the migration state reads not started and no shared database file exists in the migration directory

#### Scenario: Migration files do not survive a relaunch

- **GIVEN** a UI test launch with an in-memory store that recorded the switch
- **WHEN** the app is relaunched in UI test mode with `-BLUITestMigration disabled`
- **THEN** the migration state reads not started

#### Scenario: Saving an order in a UI test launch

- **GIVEN** a UI test launch without a migration launch argument
- **WHEN** a UI test saves an order
- **THEN** the number of write-backs on the migration status screen increases by 1
