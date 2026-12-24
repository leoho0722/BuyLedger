## Purpose

定義 iOS App 把 SwiftData V19 的資料匯入共用帳本資料庫的規則：前提檢查、冷備份、異常處置、以快照為準的完成判定與重跑，以及之後遷移階段共用的主要來源標記、單一清空入口與遷移引擎。不涵蓋匯入之後兩邊同時寫入的規則 (見 `shadow-dual-write`)，也不涵蓋狀態頁與遠端摘要的呈現 (見 `migration-diagnostics`)。

## ADDED Requirements

### Requirement: The import reads the legacy store without modifying it

The import SHALL read the SwiftData store only through read operations and SHALL NOT write, move or delete any SwiftData store file. The exporter SHALL read the stored records directly and SHALL NOT depend on any feature service or feature type. Order photos SHALL be read one order at a time, written to staging files inside the shared photo directory, and passed to the shared module by file path. Values SHALL cross into the shared module as canonical decimal strings and as epoch milliseconds floored to whole milliseconds, through Swift-callable functions without generic parameters and without byte array parameters, and the shared module SHALL return every failure as a value.

#### Scenario: The store is unchanged by an import

- **GIVEN** a legacy store wrapped by a database double that counts write calls
- **WHEN** the import runs to completion
- **THEN** the write call count is 0 and the dataset checksum of the SwiftData store is the same before and after the import

#### Scenario: Photos cross as file paths

- **GIVEN** an order with two photos
- **WHEN** the order is exported
- **THEN** each photo is written to a staging file, the shared module receives its path, and the photos of no other order are held in memory at the same time

### Requirement: The import starts only when its preconditions hold

The import SHALL start only when all of the following hold: the SwiftData bootstrap state is healthy; the migration state records SwiftData as the primary store and no unfinished move of the shared database; the available capacity for important usage is at least twice the combined size of the store file and its write-ahead log; a cold backup has been written and verified; and the shared database has no import completion marker. The import SHALL be requested from the migration engine after the root screen appears, SHALL run in the background, and SHALL NOT block any screen. The shared database file SHALL be created only after the preconditions hold. Whether the SwiftData data changed after a completed import SHALL NOT start a new import.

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

### Requirement: A verified cold backup precedes the first import

Before the first import on a device, the app SHALL copy the SwiftData store with the SQLite online backup API into `Application Support/MigrationBackups/original-<UTC time>/`. Every cold backup SHALL first be written under a temporary name, SHALL be verified with `PRAGMA integrity_check`, and SHALL be renamed to its final name only after the verification succeeds; a temporary backup left by an interruption SHALL be removed at the next launch and SHALL NOT count as a backup. That original backup SHALL NOT be overwritten or deleted by any later migration step. Later cold backups SHALL be written to `MigrationBackups/<purpose>-<UTC time>/`, and only the newest two of them SHALL be kept. The `MigrationBackups` directory SHALL NOT be excluded from device backup. When a backup cannot be written or verified, the step that needed it SHALL NOT start.

#### Scenario: Writing the original cold backup

- **WHEN** the first import starts
- **THEN** a backup file exists under `Application Support/MigrationBackups/original-<UTC time>/`, its integrity check returns `ok`, and its directory is not excluded from backup

#### Scenario: The backup fails verification

- **GIVEN** the integrity check of the copy does not return `ok`
- **WHEN** the import would start
- **THEN** the import does not start and the status records a backup failure

#### Scenario: The backup is interrupted

- **GIVEN** the app was terminated while the original backup was being written
- **WHEN** the app launches again and the import starts
- **THEN** the partial backup is removed, a new original backup is written and verified, and the import runs after it

#### Scenario: Later backups do not replace the original

- **GIVEN** an original backup
- **WHEN** three later cold backups are written
- **THEN** the original backup and the two newest later backups exist, and the oldest later backup is removed

#### Scenario: The cold backup opens with the legacy schema

- **WHEN** a model container opens the original backup with the V19 schema
- **THEN** the record count of each entity equals the count in the store at the time of the backup

### Requirement: Anomalies are recorded and handled by fixed rules

Before writing, the import SHALL scan the exported snapshot and record each anomaly as a migration issue with a code, the entity and an identifier or position, and without names, notes or amounts. The import SHALL abort on duplicate order identifiers, duplicate campaign identifiers, campaigns that share a name, reference data records with exactly the same name, enumeration raw values without a current case, amounts that cannot be converted to canonical decimal strings, and any constraint violation while writing. The import SHALL NOT merge records. Reference data names that differ only in letter case, orders that refer to a reference data name that does not exist, campaigns with more than one reminder link, and names that are canonically equivalent in Unicode but differ in bytes SHALL be imported unchanged and recorded. The scan SHALL compare names byte by byte, and SHALL report a reference that differs from an existing name only in its Unicode form as a mixed form and not as a missing reference. The order status and the customer tier are decoded by SwiftData while the snapshot is read, so the scan does not cover unknown raw values in these two fields.

##### Example: anomaly codes and handling

| Anomaly | Code | Handling |
| --- | --- | --- |
| Duplicate order identifiers | `duplicateOrderID` | abort |
| Duplicate campaign identifiers | `duplicateCampaignID` | abort |
| Campaigns that share a name | `duplicateCampaignName` | abort |
| Reference data with exactly the same name | `duplicateReferenceName` | abort |
| Enumeration raw value without a current case | `unknownEnumValue` | abort |
| Amount that cannot be converted | `invalidAmount` | abort |
| Item quantity outside the range of a 32-bit integer | `quantityOutOfRange` | abort |
| Constraint violation while writing | `constraintViolation` | abort |
| Reference data names that differ only in letter case | `caseOnlyNameDifference` | import and record |
| Order refers to a missing reference data name | `missingReference` | import and record |
| Campaign with more than one reminder link | `multipleReminderLinks` | import and record |
| Names equivalent in Unicode but with different bytes | `mixedUnicodeForm` | import and record |

#### Scenario: Duplicate order identifiers

- **GIVEN** two legacy orders with the identifier `A0001`
- **WHEN** the import runs
- **THEN** the import aborts, the shared database contains no imported records, and one issue with the code `duplicateOrderID` and the identifier `A0001` is recorded without the customer name

#### Scenario: Two categories with the same name

- **GIVEN** two legacy categories named `Snacks`
- **WHEN** the import runs
- **THEN** the import aborts and one issue with the code `duplicateReferenceName` is recorded for the category entity without the name `Snacks`

#### Scenario: Category names that differ only in letter case

- **GIVEN** legacy categories named `Snacks` and `snacks`
- **WHEN** the import runs
- **THEN** the shared database contains both categories and an issue with the code `caseOnlyNameDifference` is recorded

#### Scenario: The same category name in two Unicode forms

- **GIVEN** two legacy categories whose names are the same character, one stored in NFC and one in NFD
- **WHEN** the import runs
- **THEN** the shared database contains both categories unchanged and an issue with the code `mixedUnicodeForm` is recorded without the name

### Requirement: The import completes only when both checksums match

The import SHALL export one snapshot of the SwiftData store in a single read, and the app SHALL compute the source checksum over exactly the values it passes to the shared module, including the hashes of the photo files it wrote. The shared module SHALL write all records in one database transaction and, after the transaction commits, SHALL compute the dataset checksum of the shared database in the verification mode that recomputes every photo file hash. The import SHALL be marked complete, with the completion time, the source checksum, the app version and the record count of each entity, only when the two checksums are equal. When they differ, the ledger tables SHALL be cleared through the single clearing entry point and the attempt SHALL count as a failure that records the entity checksums of both sides and the identifiers of the differing records.

#### Scenario: A successful import

- **GIVEN** a legacy store with orders in two currencies, merged orders and photos
- **WHEN** the import runs
- **THEN** both checksums are equal, the completion marker is written, and each entity count equals the legacy count

#### Scenario: The user edits an order during the import

- **GIVEN** an import that has taken its snapshot
- **WHEN** the user saves a change to an order before the import finishes
- **THEN** the import completes, the recorded source checksum equals the checksum of the snapshot, and the change remains in the SwiftData store

### Requirement: An interrupted import starts over and stops retrying after repeated failures

When the shared database has no import completion marker, the app SHALL clear the ledger tables through the single clearing entry point before importing again, SHALL keep the existing photo files, the migration metadata and the migration issues, and SHALL reuse photo files whose hash is already present. A checksum mismatch, an aborting anomaly or an import error SHALL count as a failure in the migration metadata, and an attempt interrupted by process termination SHALL NOT count. After three consecutive failures, the app SHALL stop retrying automatically until the user starts a new check from the migration status screen, which resets the count.

The app SHALL record the start of every attempt in the migration state before the attempt begins and SHALL clear that record when the attempt ends with any result. When the start cannot be recorded, the attempt SHALL NOT begin. After five consecutive attempts that started and did not end, the app SHALL stop retrying automatically until the user starts a new check from the migration status screen, which resets this count as well. This count SHALL be separate from the failure count.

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

The app SHALL keep the migration state, including which store is primary, whether the shared database holds data that has not been landed in SwiftData, the build that last wrote the state, an unfinished move of the shared database and the number of consecutive import attempts that did not end, in `Application Support/BuyLedger-migration-state.json`, outside the shared database directory. The write sequences SHALL be kept in a separate file, `Application Support/BuyLedger-migration-sequence.json`. One synchronous owner SHALL read and write both files and SHALL offer only updates of single fields. Every write of these files SHALL be atomic, a write of the state file that cannot be synchronized to storage SHALL restore the previous content and SHALL be reported as failed, and both files SHALL be included in device backup. Fields that the build does not know SHALL be kept unchanged when a file is written. When the state file has a schema version higher than the build knows, the app SHALL NOT rewrite it and SHALL NOT import. While 2.7.0 is a rollback target, the schema version SHALL stay 1. When the state file is absent or cannot be parsed, the app SHALL treat the shared database as primary if its migration metadata records a primary switch without a later landing, or if its file exists but cannot be opened, and SHALL otherwise treat the device as never switched. When the state file is absent or cannot be parsed while the shared database opens, the app SHALL record a `migrationStateMissing` issue before it writes the inferred state. When the state file exists but cannot be read, the app SHALL NOT infer a state, SHALL NOT rewrite the file and SHALL NOT import, and SHALL read the file again when the user starts a new check. A build that uses SwiftData as its primary store SHALL write SwiftData as the primary store at launch only when the state records SwiftData as primary or records nothing, and SHALL NOT overwrite a state that records the shared database as primary.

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
- **THEN** no import starts, the file is not rewritten, and the state is needs attention until a re-check can read the file

### Requirement: The shared database is cleared or moved aside only through one entry point

The shared module SHALL provide one reset entry point with two modes. Clearing SHALL empty the ledger tables and remove the import completion marker in one transaction, and SHALL keep the other migration metadata, the migration issues and the photo files. Moving aside SHALL first record the name of the target directory and SwiftData as the primary store in the migration state in one atomic write, then close the database, rename the whole shared database directory, including the database, its write-ahead log and the photo directory, to that name, create a new empty database, copy the migration issues and the migration metadata other than the import completion marker, any other marker that records the shared database as filled, and the switch and landing records, and finally remove the unfinished move from the migration state. When the app launches with an unfinished move, it SHALL finish the move before the root screen appears, and repeating any step SHALL give the same result. When the move cannot be finished, the app SHALL show the normal interface with SwiftData as the primary store and the needs attention state, and SHALL try again at the next launch. Moving aside SHALL be used only before the root screen appears or before the shared database has been opened: after the user confirms it on a blocking screen, or when SwiftData is the primary store and the shared database file cannot be opened. When three moved-aside directories already exist, the app SHALL NOT move another one aside automatically and SHALL show the needs attention state. When the user starts a new check while the shared database is open but its migration records cannot be read, the app SHALL only record the move in the migration state, and the next launch SHALL finish it regardless of the number of moved-aside directories. Clearing SHALL be refused when the migration metadata records a primary switch without a later landing, and the migration engine SHALL NOT clear a shared database whose data has not been landed. No other component SHALL delete or rename shared database files, and a moved-aside directory SHALL NOT be deleted automatically before the legacy store is retired.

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

### Requirement: Migration operations run one at a time through a migration engine

The app SHALL route every migration operation, including the import and the re-check, through one migration engine that owns the migration mode. The engine SHALL run one operation at a time, SHALL queue later requests in the order they were sent, and SHALL keep at most one queued request of each kind. The engine SHALL accept the automatic import request once per launch, and SHALL NOT limit re-checks. The status screen and the app launch SHALL only send requests to the engine.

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
