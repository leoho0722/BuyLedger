## Purpose

定義 iOS App 把 SwiftData V19 的資料匯入共用帳本資料庫的規則：前提檢查、冷備份與它的保留期限、異常處置、以快照為準的完成判定與重跑，以及主要來源標記、單一清空入口與遷移引擎。不涵蓋何時切換與舊 store 的退役 (見 `primary-store-switch`)，也不涵蓋狀態頁與遠端摘要的呈現 (見 `migration-diagnostics`)。

## ADDED Requirements

### Requirement: The cold backup is deleted 30 days after the switch

On launch, when at least 30 days have passed since the later of the recorded switch time and the recorded write-back stop time, the app SHALL delete the landing and alignment backups under `Application Support/MigrationBackups/`. The original backup written before the first import SHALL be kept until a later change removes SwiftData, and a moved-aside shared database directory SHALL NOT be deleted automatically. The elapsed time SHALL be computed from the injected current time. A device without a recorded switch SHALL keep every backup.

#### Scenario: Before 30 days

- **GIVEN** the write-back stopped 29 days ago, after the switch
- **WHEN** the app launches
- **THEN** the landing and alignment backups still exist

#### Scenario: After 30 days

- **GIVEN** the write-back stopped 31 days ago, after the switch
- **WHEN** the app launches
- **THEN** the landing and alignment backups no longer exist, the original backup and every moved-aside shared database directory still exist, and the shared database is unchanged

#### Scenario: No switch recorded

- **GIVEN** the import completed but the switch was aborted 40 days ago
- **WHEN** the app launches
- **THEN** every backup under `MigrationBackups/` still exists

## MODIFIED Requirements

### Requirement: The import starts only when its preconditions hold

The import SHALL start only when all of the following hold: the SwiftData store can be opened; the migration state records SwiftData as the primary store and no unfinished move of the shared database; the available capacity for important usage is at least twice the combined size of the store file and its write-ahead log; a cold backup has been written and verified; the shared database has no import completion marker or has a pending rebuild; and it is not the case that SwiftData has no order while the shared database has orders. Unfinished cold backups SHALL be deleted before the available capacity is checked. The switch procedure of `primary-store-switch` SHALL run the import while the preparing screen is shown. Any other import SHALL run only after the user confirmed on a blocking screen to import a retired legacy store again. No import SHALL run after the normal interface has appeared. The shared database file SHALL be created only after the preconditions hold. Whether the SwiftData data changed after a completed import SHALL NOT start a new import.

#### Scenario: The store failed to open

- **GIVEN** a SwiftData store that cannot be opened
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
- **WHEN** the app launches, or an import or a re-check is requested
- **THEN** no import starts and the migration state still records the shared database

#### Scenario: A rebuild was interrupted before it started

- **GIVEN** the shared database has an import completion marker and a pending rebuild
- **WHEN** the app launches
- **THEN** the import runs again from SwiftData

#### Scenario: SwiftData is empty and the shared database is not

- **GIVEN** SwiftData has no order, and the shared database has 12 orders and no import completion marker
- **WHEN** an import is requested
- **THEN** the import does not start and the shared database still has 12 orders

### Requirement: The primary-store marker is kept outside the shared database

The app SHALL keep the migration state, including which store is primary, whether the shared database holds data that has not been landed in SwiftData, the build that last wrote the state, an unfinished move of the shared database, the retirement of the legacy store and the number of consecutive import attempts that did not end, in `Application Support/BuyLedger-migration-state.json`, outside the shared database directory. The write sequences of an earlier build, the number of consecutive launches that did not finish opening the shared database and the mark that the shared database may hold the only copy of the orders SHALL be kept in a separate file, `Application Support/BuyLedger-migration-sequence.json`, which SHALL be deleted once it holds only default values. One synchronous owner SHALL read and write both files and SHALL offer only updates of the fields that belong to one event. Every write of these files SHALL be atomic, a write of the state file that cannot be synchronized to storage SHALL restore the previous content and SHALL be reported as failed, and both files SHALL be included in device backup. Fields that the build does not know SHALL be kept unchanged when a file is written. When the state file has a schema version higher than the build knows, the app SHALL NOT rewrite it and SHALL NOT import. While 2.7.0 is a rollback target, the schema version SHALL stay 1. When the state file is absent or cannot be parsed, the app SHALL treat the shared database as primary if its migration metadata records a primary switch without a later landing, or if its file exists but cannot be opened, and SHALL otherwise treat the device as never switched. A state that was inferred while the shared database could not be opened carries no switch time; the app SHALL infer it again from the migration metadata at the first launch or retry that can read the metadata, before an import starts, and SHALL show the blocking screen when the new state cannot be written. When the state file is absent or cannot be parsed while the shared database opens, or when a state without a switch time is inferred again, the app SHALL record a `migrationStateMissing` issue before it writes the inferred state. When the state file exists but cannot be read, the app SHALL NOT infer a state, SHALL NOT rewrite the file and SHALL NOT import, and SHALL read the file again when the user retries. Only when the user confirms continuing with the data on this device SHALL the app keep that file under another name and write a new state. A state that records the shared database as primary SHALL be changed to SwiftData only when it is inferred again as described above or when the user confirmed moving the shared database aside.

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

### Requirement: An interrupted import starts over and stops retrying after repeated failures

While the migration state records SwiftData as the primary store, when the shared database has no import completion marker, the app SHALL clear the ledger tables through the single clearing entry point when importing again, after every record and photo of SwiftData has been read and right before the new records are written, SHALL keep the existing photo files, the migration metadata and the migration issues, and SHALL reuse photo files whose hash is already present. A checksum mismatch, an aborting anomaly or an import error SHALL count as a failure in the migration metadata, and an attempt interrupted by process termination SHALL NOT count. After three consecutive failures, the app SHALL stop retrying automatically until the user retries.

The app SHALL record the start of every attempt in the migration state before the attempt begins and SHALL clear that record when the attempt ends with any result. When the start cannot be recorded, the attempt SHALL NOT begin. After five consecutive attempts that started and did not end, the app SHALL stop retrying automatically until the user retries. This count SHALL be separate from the failure count, and the comparison and the rebuild of the switch procedure SHALL use the same count.

A retry by the user on the blocking screen of `primary-store-switch`, or a re-check on the migration status screen opened from it, SHALL run one attempt although either limit is reached. It SHALL NOT reset a count: a failed attempt adds to the failure count and an interrupted one to the interruption count, a completed import resets the failure count, and an attempt that ended with any result resets the interruption count. Automatic attempts SHALL stay stopped when the attempt fails or is interrupted.

While the migration state records the shared database as the primary store, the app SHALL NOT clear the shared database or import into it because it has none of the three completion records, that is, a completed import, the absence of legacy data and an empty start, and SHALL treat such a database as unavailable as defined by "A shared database that cannot be opened blocks the normal interface" in `primary-store-switch`.

#### Scenario: The app is terminated during the import

- **GIVEN** the app was terminated after the photo files were written and before the completion marker
- **WHEN** the app launches again
- **THEN** the ledger tables are cleared, the existing photo files are reused without being rewritten, a new import runs to completion, and the failure count is unchanged

#### Scenario: Three failures in a row

- **GIVEN** three consecutive attempts ended with a failure
- **WHEN** the app launches
- **THEN** no import starts until the user retries or taps the re-check action

#### Scenario: Repeated interruptions stop automatic retries

- **GIVEN** five consecutive attempts started and were terminated before they ended
- **WHEN** the app launches
- **THEN** no import starts, the state is needs attention, and a retry runs one import and resets the count when it ends

#### Scenario: The failure count survives clearing the ledger

- **GIVEN** two consecutive failures were recorded
- **WHEN** the ledger tables are cleared before the next attempt
- **THEN** the recorded failure count is still 2

#### Scenario: A missing completion marker after the switch

- **GIVEN** the migration state records the shared database as the primary store, and the shared database has none of the three completion records
- **WHEN** the app launches
- **THEN** no ledger row is cleared, no import starts, no SwiftData record is changed, and the persistence failure screen for the shared database is shown

#### Scenario: A retry past the limit fails

- **GIVEN** the blocking screen after three failed imports
- **WHEN** the user retries, the import fails again, and the app launches again
- **THEN** the retry ran one import, and the new launch shows the blocking screen without starting another one

### Requirement: The import completes only when both checksums match

The import SHALL export one snapshot of the SwiftData store in a single read, and the app SHALL compute the source checksum over exactly the values it passes to the shared module, including the hashes of the photo files it wrote. The shared module SHALL write all records in one database transaction and, after the transaction commits, SHALL compute the dataset checksum of the shared database with the content check that recomputes the hash of every photo file. The import SHALL be marked complete, with the completion time, the source checksum, the app version and the record count of each entity, only when the two checksums are equal. When they differ, the ledger tables SHALL be cleared through the single clearing entry point and the attempt SHALL count as a failure that records the entity checksums of both sides and the identifiers of the differing records.

#### Scenario: A successful import

- **GIVEN** a legacy store with orders in two currencies, merged orders and photos
- **WHEN** the import runs
- **THEN** both checksums are equal, the completion marker is written, and each entity count equals the legacy count

#### Scenario: The user edits an order during the import

- **GIVEN** an import that has taken its snapshot
- **WHEN** the user saves a change to an order before the import finishes
- **THEN** the import completes, the recorded source checksum equals the checksum of the snapshot, and the change remains in the SwiftData store

### Requirement: The shared database is cleared or moved aside only through one entry point

The shared module SHALL provide one reset entry point with two modes. Clearing SHALL empty the ledger tables and remove the three completion records and the other records about the imported content in one transaction, and SHALL keep the other migration metadata, the migration issues and the photo files. Moving aside SHALL first record the name of the target directory and SwiftData as the primary store in the migration state in one atomic write, then close the database, rename the whole shared database directory, including the database, its write-ahead log and the photo directory, to that name, create a new empty database, copy the migration issues and the migration metadata other than the three completion records, the records about the imported content, and the switch and landing records, and finally remove the unfinished move from the migration state. When the migration state records a retirement without a later rollback landing, the app SHALL write it into the new database, and it SHALL take precedence over the record of the moved database; otherwise the record of the moved database applies. When the reason for the move is three interrupted launches in a row, the app SHALL rename the directory without opening the database in it, SHALL copy nothing from it, SHALL write the retirement of the legacy store that the migration state records into the new database, and SHALL record an issue in the new database that the migration records were lost. When the app launches with an unfinished move, it SHALL finish the move before the root screen appears, and repeating any step SHALL give the same result. The exception is a move that renames without opening: when a launch interrupted it, the next launch SHALL show the blocking screen without opening the old or the new shared database, and a retry by the user SHALL finish the move to the recorded name without opening the old files. When the move cannot be finished, the app SHALL show the blocking screen of `primary-store-switch`, whose retry SHALL try the move again in the same launch, and SHALL try again at the next launch. Moving aside SHALL be used only before the root screen appears or before the shared database has been opened: after the user confirms it on a blocking screen, when the user starts empty or imports again on the recovery screen of a retired legacy store while the shared database cannot be used for that choice, when the user retries after three interrupted launches in a row while SwiftData is the primary store and has orders, when SwiftData is the primary store and has orders and the shared database cannot be opened or read, before a switch when SwiftData is the primary store and the shared database fails its quick integrity check, or when an import would clear a shared database that has orders and that an earlier launch skipped while SwiftData had none, because it may hold the only copy of the orders. When three moved-aside directories already exist, the app SHALL NOT move another one aside automatically and SHALL show the blocking screen that states so; a retry or another action that the user requests on a blocking screen SHALL move one more aside. A shared database that has orders and fails its quick integrity check, or that cannot be opened or read, SHALL NOT be moved aside automatically or by a retry while SwiftData has no order or cannot count them, because it may hold the only copy of the orders. When it cannot be opened or read and SwiftData has no order, the blocking screen SHALL offer a retry and, after a confirmation, to move it aside. When an import would clear a shared database that may hold the only copy of the orders, the app SHALL NOT start that import: it SHALL record the move in the migration state and SHALL finish the move and import in the same launch, regardless of the number of moved-aside directories, and each launch that skipped the shared database SHALL lead to at most one such move. Clearing SHALL be refused when the migration metadata records a primary switch without a later landing, and the migration engine SHALL NOT clear a shared database whose data has not been landed. No other component SHALL delete or rename shared database files, and a moved-aside directory SHALL NOT be deleted automatically.

#### Scenario: Moving the shared database aside

- **GIVEN** a shared database whose statistics and issues can be read and a confirmed request to move it aside
- **WHEN** the move finishes
- **THEN** the shared database directory has been renamed with the UTC time, its photo files moved with it, the new database has the statistics and issues but none of the three completion records and no switch record, and an order saved through an already created repository is stored in the new database only

#### Scenario: The move is interrupted between any two steps

- **GIVEN** the app was terminated after the state was written, after the directory was renamed, after the new database was created, or after the metadata was copied
- **WHEN** the app launches again
- **THEN** the move finishes before the root screen appears, exactly one moved-aside directory exists, the shared database is not the primary store when the launch path is decided, no SwiftData record is changed by the move, and in the same launch a device whose legacy store is waiting for import is imported and switched while a retired device shows the recovery screen

#### Scenario: Rebuilding after a landing

- **GIVEN** shared database metadata that records a primary switch and a later landing
- **WHEN** the shared database must be rebuilt from SwiftData
- **THEN** the ledger tables are cleared in place and no directory is moved aside

#### Scenario: Clearing is refused after a recorded switch

- **GIVEN** shared database metadata that records a primary switch without a later landing
- **WHEN** clearing is requested
- **THEN** the request is refused and no ledger row is removed

#### Scenario: The shared database cannot be opened

- **GIVEN** a shared database file that cannot be opened, a migration state that records SwiftData as primary and no retired legacy store, and a SwiftData store with orders
- **WHEN** the app launches
- **THEN** the shared database directory is moved aside before the root screen appears, a new database is created, and the import runs afterwards

#### Scenario: Retrying with an open but unreadable shared database

- **GIVEN** a legacy store that is waiting for import, three moved-aside directories, and a shared database that opens but whose migration records cannot be read
- **WHEN** the app launches and the user then retries
- **THEN** the launch moves nothing and shows the blocking screen that states that too many copies are kept, and the retry moves the shared database aside, imports and switches in the same launch

#### Scenario: The only copy of the orders must be rebuilt

- **GIVEN** three moved-aside directories, a shared database kept because it may hold the only copy of the orders, and a SwiftData store with a new order
- **WHEN** an import would clear the shared database, because the user retries on the blocking screen or because the app is launched again
- **THEN** the shared database is not cleared, it is moved aside in the same launch before the root screen appears, and the import and the switch run afterwards

#### Scenario: Moving aside without opening the old database

- **GIVEN** SwiftData is the primary store and has orders, the statistics of the shared database show 30 comparisons, and three launches in a row were interrupted
- **WHEN** the user retries on the blocking screen
- **THEN** the old directory has been renamed and was not opened, the new database counts no earlier comparison, and its issue list states that the migration records were lost

#### Scenario: Moving aside without opening is interrupted

- **GIVEN** a retry after three interrupted launches that was terminated after the directory was renamed and before the new database was complete
- **WHEN** the app launches again and the user retries
- **THEN** the launch shows the blocking screen without opening a shared database, the retry finishes the move with exactly one moved-aside directory, and the import and the switch run afterwards

#### Scenario: The move cannot be finished

- **GIVEN** an unfinished move whose directory cannot be renamed
- **WHEN** the app launches, renaming becomes possible, and the user retries
- **THEN** the launch shows the blocking screen, and the retry finishes the move, imports and switches in the same launch

### Requirement: Migration operations run one at a time through a migration engine

The app SHALL route every migration operation, including the import, the re-check, and the comparison and the rebuild of the switch procedure, through one migration engine that owns the migration mode. The engine SHALL run one operation at a time, SHALL queue later requests in the order they were sent, and SHALL keep at most one queued request of each kind. The engine SHALL accept the preparation of the shared database, which includes the import and the switch, only while the launch path has not been decided, and an action of a blocking screen only while the same reason is shown. After the normal interface has appeared, it SHALL accept once per launch the request that cleans up after the launch, which only deletes unfinished and expired cold backups and photo files that no order uses, and it SHALL NOT limit re-checks, which then only read the content of the status screen again. While a blocking screen is shown, a re-check SHALL be a retry as defined by `primary-store-switch`. Each rule SHALL be checked when the request is sent and again when it is about to run. Every operation that reads or writes the ledger of either store SHALL end before the normal interface appears, so that a write of the user never waits for one. The status screen and the app launch SHALL only send requests to the engine. The only exception is the user's choice to move the files of the SwiftData store to a backup directory: the app launch SHALL perform it directly and once per confirmation, only while the reason for which it was offered is still shown, SHALL offer no other action while it runs, and SHALL require a new launch afterwards.

#### Scenario: Re-check during an import

- **GIVEN** an import in progress
- **WHEN** the user taps the re-check action twice
- **THEN** no second import runs at the same time, and one re-check runs after the import ends

#### Scenario: Requests run in the order they were sent

- **GIVEN** an import in progress
- **WHEN** two requests of different kinds are sent
- **THEN** they run one after the other in the order they were sent

#### Scenario: A second window requests the import

- **GIVEN** the normal interface, and a request to clean up after the launch that ended in this launch
- **WHEN** a second window sends the same request again
- **THEN** it does not run again, and a re-check still runs

#### Scenario: A second window prepares the shared database

- **GIVEN** a launch that already shows the normal interface
- **WHEN** a second window requests the preparation of the shared database
- **THEN** the request is not run, and the second window shows the normal interface
