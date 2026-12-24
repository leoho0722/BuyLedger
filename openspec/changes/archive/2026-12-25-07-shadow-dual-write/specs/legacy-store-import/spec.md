## MODIFIED Requirements

### Requirement: The import starts only when its preconditions hold

The import SHALL start only when all of the following hold: the SwiftData bootstrap state is healthy; the migration state records SwiftData as the primary store and no unfinished move of the shared database; the available capacity for important usage is at least twice the combined size of the store file and its write-ahead log; a cold backup has been written and verified; the shared database has no import completion marker or has a pending rebuild; and it is not the case that SwiftData has no order while the shared database has orders, unless the user chose to continue empty. The import SHALL be requested from the migration engine after the root screen appears, SHALL run in the background, and SHALL NOT block any screen. The shared database file SHALL be created only after the preconditions hold. Whether the SwiftData data changed after a completed import SHALL NOT start a new import.

#### Scenario: The store failed to open

- **GIVEN** the SwiftData bootstrap state is degraded
- **WHEN** the app launches
- **THEN** no import starts and the shared database is not created

#### Scenario: Not enough free space

- **GIVEN** the store and its log occupy 300 MB and 500 MB are available
- **WHEN** the import preconditions are checked
- **THEN** the import does not start and the status records insufficient space

#### Scenario: An import already completed

- **GIVEN** the shared database has an import completion marker and orders were added to SwiftData afterwards
- **WHEN** the app launches
- **THEN** no import starts

#### Scenario: The migration state records the shared database as primary

- **GIVEN** the migration state records the shared database as the primary store
- **WHEN** a build that uses SwiftData as its primary store launches
- **THEN** no import starts and the migration state is not rewritten to SwiftData by the import

#### Scenario: A rebuild was interrupted before it started

- **GIVEN** the shared database has an import completion marker and a pending rebuild
- **WHEN** the app launches
- **THEN** the import runs again from SwiftData

#### Scenario: SwiftData is empty and the shared database is not

- **GIVEN** SwiftData has no order, and the shared database has 12 orders and no import completion marker
- **WHEN** an import is requested
- **THEN** the import does not start and the shared database still has 12 orders

### Requirement: An interrupted import starts over and stops retrying after repeated failures

When the shared database has no import completion marker, the app SHALL clear the ledger tables through the single clearing entry point when importing again, after every record and photo of SwiftData has been read and right before the new records are written, SHALL keep the existing photo files, the migration metadata and the migration issues, and SHALL reuse photo files whose hash is already present. A checksum mismatch, an aborting anomaly or an import error SHALL count as a failure in the migration metadata, and an attempt interrupted by process termination SHALL NOT count. After three consecutive failures, the app SHALL stop retrying automatically until the user starts a new check from the migration status screen, which resets the count.

The app SHALL record the start of every attempt in the migration state before the attempt begins and SHALL clear that record when the attempt ends with any result. When the start cannot be recorded, the attempt SHALL NOT begin. After five consecutive attempts that started and did not end, the app SHALL stop retrying automatically until the user starts a new check from the migration status screen, which resets this count as well. This count SHALL be separate from the failure count, and rebuilds and comparisons of the shadow period SHALL use the same count.

#### Scenario: The app is terminated during the import

- **GIVEN** the app was terminated after the photo files were written and before the completion marker
- **WHEN** the app launches again
- **THEN** the ledger tables are cleared, the existing photo files are reused without being rewritten, a new import runs to completion, and the failure count is unchanged

#### Scenario: Three failures in a row

- **GIVEN** three consecutive attempts ended with a failure
- **WHEN** the app launches
- **THEN** no import starts until the user taps the re-check action

#### Scenario: Repeated interruptions stop automatic retries

- **GIVEN** five consecutive attempts started and were terminated before they ended
- **WHEN** the app launches
- **THEN** no import starts, the state is needs attention, and a re-check runs one import and resets the count when it ends

#### Scenario: The failure count survives clearing the ledger

- **GIVEN** two consecutive failures were recorded
- **WHEN** the ledger tables are cleared before the next attempt
- **THEN** the recorded failure count is still 2

### Requirement: The primary-store marker is kept outside the shared database

The app SHALL keep the migration state, including which store is primary, whether the shared database holds data that has not been landed in SwiftData, the build that last wrote the state, an unfinished move of the shared database and the number of consecutive import attempts that did not end, in `Application Support/BuyLedger-migration-state.json`, outside the shared database directory. The write sequences and the number of consecutive launches that did not finish opening the shared database SHALL be kept in a separate file, `Application Support/BuyLedger-migration-sequence.json`. One synchronous owner SHALL read and write both files and SHALL offer only updates of the fields that belong to one event. Every write of these files SHALL be atomic, a write of the state file that cannot be synchronized to storage SHALL restore the previous content and SHALL be reported as failed, and both files SHALL be included in device backup. Fields that the build does not know SHALL be kept unchanged when a file is written. When the state file has a schema version higher than the build knows, the app SHALL NOT rewrite it and SHALL NOT import. While 2.7.0 is a rollback target, the schema version SHALL stay 1. When the state file is absent or cannot be parsed, the app SHALL treat the shared database as primary if its migration metadata records a primary switch without a later landing, or if its file exists but cannot be opened, and SHALL otherwise treat the device as never switched. A state that was inferred while the shared database could not be opened carries no switch time; the app SHALL infer it again from the migration metadata at the first launch or retry that can read the metadata, before an import or a landing starts, and SHALL show the blocking screen when the new state cannot be written. When the state file is absent or cannot be parsed while the shared database opens, or when a state without a switch time is inferred again, the app SHALL record a `migrationStateMissing` issue before it writes the inferred state. When the state file exists but cannot be read, the app SHALL NOT infer a state, SHALL NOT rewrite the file and SHALL NOT import, and SHALL read the file again when the user retries or starts a new check. Only when the user confirms continuing with the data on this device SHALL the app keep that file under another name and write a new state. A build that uses SwiftData as its primary store SHALL write SwiftData as the primary store at launch only when the state records SwiftData as primary or records nothing, or when a state inferred again as described above shows that SwiftData is primary, and SHALL NOT overwrite a state that records the shared database as primary, except when it infers that state again as described above.

#### Scenario: The state file is missing after a switch

- **GIVEN** no migration state file and shared database metadata that records a primary switch
- **WHEN** the migration state is read
- **THEN** the shared database is reported as primary and as not landed, and a `migrationStateMissing` issue is recorded

#### Scenario: The state file is missing after a landing

- **GIVEN** no migration state file and shared database metadata that records a primary switch and a later landing
- **WHEN** the migration state is read
- **THEN** SwiftData is reported as primary

#### Scenario: The state file is missing and the shared database cannot be opened

- **GIVEN** no migration state file and a shared database file that cannot be opened
- **WHEN** the migration state is read
- **THEN** the shared database is reported as primary and no import starts

#### Scenario: An inferred primary store is confirmed later

- **GIVEN** a device that never switched, whose state file was lost and was inferred as shared while the shared database could not be opened
- **WHEN** the app launches after the shared database opens again
- **THEN** a `migrationStateMissing` issue is recorded, SwiftData is recorded as primary, no landing runs, and every order that SwiftData holds is still there

#### Scenario: A field written by a newer build

- **GIVEN** a migration state file with schema version 1 that contains a field unknown to the build
- **WHEN** the build updates another field
- **THEN** the unknown field is still in the file with its value

#### Scenario: Concurrent updates

- **GIVEN** the write sequences and the primary store are updated from two threads at the same time
- **WHEN** both have finished
- **THEN** no update of either is lost

#### Scenario: A new device

- **GIVEN** no migration state file and no shared database
- **WHEN** the migration state is read
- **THEN** SwiftData is reported as primary and no issue is recorded

#### Scenario: A state write is interrupted

- **GIVEN** a migration state file that records SwiftData as primary
- **WHEN** a write of a new state fails before it completes
- **THEN** the file still holds the previous state

#### Scenario: The state file exists but cannot be read

- **GIVEN** a migration state file that exists and cannot be read
- **WHEN** the app launches
- **THEN** no import starts, the file is not rewritten, and a blocking screen is shown until a retry can read the file or the user continues with the data on this device

### Requirement: The shared database is cleared or moved aside only through one entry point

The shared module SHALL provide one reset entry point with two modes. Clearing SHALL empty the ledger tables and remove the import completion marker in one transaction, and SHALL keep the other migration metadata, the migration issues and the photo files. Moving aside SHALL first record the name of the target directory and SwiftData as the primary store in the migration state in one atomic write, then close the database, rename the whole shared database directory, including the database, its write-ahead log and the photo directory, to that name, create a new empty database, copy the migration issues and the migration metadata other than the import completion marker, any other marker that records the shared database as filled, and the switch and landing records, and finally remove the unfinished move from the migration state. When the app launches with an unfinished move, it SHALL finish the move before the root screen appears, and repeating any step SHALL give the same result. When the move cannot be finished, the app SHALL show the normal interface with SwiftData as the primary store and the needs attention state, and SHALL try again at the next launch. Moving aside SHALL be used only before the root screen appears or before the shared database has been opened: after the user confirms it on a blocking screen, when SwiftData is the primary store and the shared database file cannot be opened, or when a shared database that may hold the only copy of the orders must be rebuilt, as defined by `shadow-dual-write`. When three moved-aside directories already exist, the app SHALL NOT move another one aside automatically and SHALL show the needs attention state. When the user starts a new check while the shared database is open but its migration records cannot be read, the app SHALL only record the move in the migration state, and the next launch SHALL finish it regardless of the number of moved-aside directories. The same SHALL hold for the move of a shared database that may hold the only copy of the orders: it is recorded while the shared database is open, and each launch that skipped the shared database leads to at most one such move. Clearing SHALL be refused when the migration metadata records a primary switch without a later landing, and the migration engine SHALL NOT clear a shared database whose data has not been landed. No other component SHALL delete or rename shared database files, and a moved-aside directory SHALL NOT be deleted automatically before the legacy store is retired.

#### Scenario: Moving the shared database aside

- **GIVEN** a shared database whose statistics and issues can be read and a confirmed request to move it aside
- **WHEN** the move finishes
- **THEN** the shared database directory has been renamed with the UTC time, its photo files moved with it, the new database has the statistics and issues but no import completion marker and no switch record, and an order saved through an already created repository is stored in the new database only

#### Scenario: The move is interrupted between any two steps

- **GIVEN** the app was terminated after the state was written, after the directory was renamed, after the new database was created, or after the metadata was copied
- **WHEN** the app launches again
- **THEN** the move finishes before the root screen appears, exactly one moved-aside directory exists, SwiftData is the primary store, and no SwiftData record is changed by the move

#### Scenario: Rebuilding after a landing

- **GIVEN** shared database metadata that records a primary switch and a later landing
- **WHEN** the shared database must be rebuilt from SwiftData
- **THEN** the ledger tables are cleared in place and no directory is moved aside

#### Scenario: Clearing is refused after a recorded switch

- **GIVEN** shared database metadata that records a primary switch without a later landing
- **WHEN** clearing is requested
- **THEN** the request is refused and no ledger row is removed

#### Scenario: The shared database cannot be opened

- **GIVEN** a shared database file that cannot be opened and a migration state that records SwiftData as primary
- **WHEN** the app launches
- **THEN** the shared database directory is moved aside before the root screen appears, a new database is created, and the import runs afterwards

#### Scenario: Re-check with an open but unreadable shared database

- **GIVEN** three moved-aside directories and a shared database that opens but whose migration records cannot be read
- **WHEN** the user taps the re-check action and then launches the app again
- **THEN** the re-check moves nothing, the next launch moves the shared database aside before the root screen appears, and the import runs afterwards

#### Scenario: The only copy of the orders must be rebuilt

- **GIVEN** three moved-aside directories, a shared database kept because it may hold the only copy of the orders, and a SwiftData store with a new order
- **WHEN** an import would clear the shared database and the app is launched again
- **THEN** the shared database is not cleared, the next launch moves it aside before the root screen appears, and the import runs afterwards

### Requirement: Migration operations run one at a time through a migration engine

The app SHALL route every migration operation, including the import, the re-check, the comparison, the rebuild, the landing and the formula reconciliation, through one migration engine that owns the migration mode. The engine SHALL run one operation at a time, SHALL queue later requests in the order they were sent, and SHALL keep at most one queued request of each kind. The engine SHALL accept the automatic import request once per launch, SHALL accept the preparation of the shared database and the actions of a blocking screen only before the normal interface appears, and SHALL NOT limit re-checks and comparisons. Each rule SHALL be checked when the request is sent and again when it is about to run. A write of the user SHALL NOT wait for an operation of the engine, except while a snapshot of SwiftData is taken. The status screen and the app launch SHALL only send requests to the engine.

#### Scenario: Re-check during an import

- **GIVEN** an import in progress
- **WHEN** the user taps the re-check action twice
- **THEN** no second import runs at the same time, and one re-check runs after the import ends

#### Scenario: Requests run in the order they were sent

- **GIVEN** an import in progress
- **WHEN** two requests of different kinds are sent
- **THEN** they run one after the other in the order they were sent

#### Scenario: A second window requests the import

- **GIVEN** an automatic import that ended in this launch
- **WHEN** a second window requests the import again
- **THEN** no second import runs, and a re-check still runs

#### Scenario: A second window prepares the shared database

- **GIVEN** a launch that already shows the normal interface
- **WHEN** a second window requests the preparation of the shared database
- **THEN** the request is not run, and the second window shows the normal interface

#### Scenario: Saving during an import

- **GIVEN** an import that is writing its cold backup
- **WHEN** the user saves an order
- **THEN** the save returns before the import ends
