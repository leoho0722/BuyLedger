## MODIFIED Requirements

### Requirement: UI test launches isolate migration files and do not import by default

In UI test mode, the app SHALL place the shared database, the photo directory, the migration state and sequence files, the moved-aside directories and the cold backups in a migration directory owned by the UI test store, and SHALL NOT read or write the production locations of these files. An in-memory UI test store SHALL get a new migration directory on every launch, and resetting a file-based UI test store SHALL remove its migration directory. A UI test launch SHALL NOT start an import, a comparison or a shared write unless the launch arguments request a completed migration. When the launch argument `-BLUITestMigration completed` is present, the app SHALL complete the import from the seeded data before the root screen appears, and later writes of that launch SHALL be repeated on the shared database. With an in-memory UI test store, the cold backup step SHALL be recorded as skipped.

#### Scenario: A default UI test launch does not import

- **WHEN** the app launches in UI test mode without a migration launch argument
- **THEN** the migration state reads not started and no shared database file exists in the migration directory

#### Scenario: A migration UI test launch

- **WHEN** the app launches in UI test mode with `-BLUITestMigration completed` and the default seed profile
- **THEN** the migration status screen reads completed before any interaction, and the order counts of both stores are equal

#### Scenario: Migration files do not survive a relaunch

- **GIVEN** a UI test launch with an in-memory store that completed the import
- **WHEN** the app is relaunched in UI test mode without a migration launch argument
- **THEN** the migration state reads not started

#### Scenario: Saving an order in a migration UI test launch

- **GIVEN** a UI test launch with `-BLUITestMigration completed`
- **WHEN** a UI test saves an order
- **THEN** the number of shared writes on the migration status screen increases by 1
