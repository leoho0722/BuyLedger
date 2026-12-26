## Purpose

定義 iOS App 把 SwiftData V19 的資料匯入共用帳本資料庫的規則：前提檢查、冷備份、異常處置、以快照為準的完成判定與重跑，以及之後遷移階段共用的主要來源標記、單一清空入口與遷移引擎。不涵蓋匯入之後兩邊同時寫入的規則 (見 `shadow-dual-write`)，也不涵蓋狀態頁與遠端摘要的呈現 (見 `migration-diagnostics`)。

## MODIFIED Requirements

### Requirement: An interrupted import starts over and stops retrying after repeated failures

While the migration state records SwiftData as the primary store, when the shared database has no import completion marker, the app SHALL clear the ledger tables through the single clearing entry point when importing again, after every record and photo of SwiftData has been read and right before the new records are written, SHALL keep the existing photo files, the migration metadata and the migration issues, and SHALL reuse photo files whose hash is already present. A checksum mismatch, an aborting anomaly or an import error SHALL count as a failure in the migration metadata, and an attempt interrupted by process termination SHALL NOT count. After three consecutive failures, the app SHALL stop retrying automatically until the user starts a new check from the migration status screen, which resets the count.

The app SHALL record the start of every attempt in the migration state before the attempt begins and SHALL clear that record when the attempt ends with any result. When the start cannot be recorded, the attempt SHALL NOT begin. After five consecutive attempts that started and did not end, the app SHALL stop retrying automatically until the user starts a new check from the migration status screen, which resets this count as well. This count SHALL be separate from the failure count, and rebuilds and comparisons of the shadow period SHALL use the same count.

While the migration state records the shared database as the primary store, the app SHALL NOT clear the shared database or import into it because a completion marker is missing, and SHALL treat such a database as unavailable as defined by `primary-store-switch`.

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

#### Scenario: A missing completion marker after the switch

- **GIVEN** the migration state records the shared database as the primary store and the import completion marker is missing
- **WHEN** the app launches
- **THEN** no ledger row is cleared, no import starts, no SwiftData record is changed, and the blocking screen for the shared database is shown

### Requirement: The import starts only when its preconditions hold

The import SHALL start only when all of the following hold: the SwiftData bootstrap state is healthy; the migration state records SwiftData as the primary store and no unfinished move of the shared database; the available capacity for important usage is at least twice the combined size of the store file and its write-ahead log; a cold backup has been written and verified; the shared database has no import completion marker or has a pending rebuild; and it is not the case that SwiftData has no order while the shared database has orders, unless the user chose to continue empty. In a build whose constant selects SwiftData, the import SHALL be requested from the migration engine after the root screen appears, SHALL run in the background, and SHALL NOT block any screen. In a build whose constant selects the shared database, the switch procedure of `primary-store-switch` SHALL run the import while the preparing screen is shown, and after that the import SHALL run only when the user requests a recheck. The shared database file SHALL be created only after the preconditions hold. Whether the SwiftData data changed after a completed import SHALL NOT start a new import.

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

### Requirement: The shared database is cleared or moved aside only through one entry point

The shared module SHALL provide one reset entry point with two modes. Clearing SHALL empty the ledger tables and remove the import completion marker in one transaction, and SHALL keep the other migration metadata, the migration issues and the photo files. Moving aside SHALL first record the name of the target directory and SwiftData as the primary store in the migration state in one atomic write, then close the database, rename the whole shared database directory, including the database, its write-ahead log and the photo directory, to that name, create a new empty database, copy the migration issues and the migration metadata other than the import completion marker, any other marker that records the shared database as filled, and the switch and landing records, and finally remove the unfinished move from the migration state. When the app launches with an unfinished move, it SHALL finish the move before the root screen appears, and repeating any step SHALL give the same result. When the move cannot be finished, the app SHALL show the normal interface with SwiftData as the primary store and the needs attention state, and SHALL try again at the next launch. Moving aside SHALL be used only before the root screen appears or before the shared database has been opened: after the user confirms it on a blocking screen, when SwiftData is the primary store and the shared database file cannot be opened, before a switch when SwiftData is the primary store and the shared database fails its quick integrity check, or when a shared database that may hold the only copy of the orders must be rebuilt, as defined by `shadow-dual-write`. When three moved-aside directories already exist, the app SHALL NOT move another one aside automatically and SHALL show the needs attention state. When the user starts a new check while the shared database is open but its migration records cannot be read, or while SwiftData is the primary store and the open shared database fails its quick integrity check, the app SHALL only record the move in the migration state, and the next launch SHALL finish it regardless of the number of moved-aside directories. A shared database that fails its quick integrity check SHALL NOT be moved aside automatically or by a new check while it has orders and SwiftData has none or cannot count them, because it may hold the only copy of the orders. The same SHALL hold for the move of a shared database that may hold the only copy of the orders: it is recorded while the shared database is open, and each launch that skipped the shared database leads to at most one such move. Clearing SHALL be refused when the migration metadata records a primary switch without a later landing, and the migration engine SHALL NOT clear a shared database whose data has not been landed. No other component SHALL delete or rename shared database files, and a moved-aside directory SHALL NOT be deleted automatically before the legacy store is retired.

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
