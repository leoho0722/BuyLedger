## ADDED Requirements

### Requirement: The iOS launch opens, upgrades and checks the ledger before the normal interface

On launch, the iOS app SHALL finish an interrupted move of the ledger, SHALL open the existing shared database and upgrade it to the schema version of the app, and SHALL run a quick integrity check before the normal interface appears. After the check has passed, it SHALL clean up photo files that no order uses. The app SHALL create an empty ledger only when the database is reported as missing and none of the files listed in "Files of the removed SwiftData store are deleted after the ledger is confirmed usable" exists. When such a file exists and the database is missing, the app SHALL treat the ledger as lost, SHALL NOT create a database and SHALL NOT delete any file.

The app SHALL keep a launch record outside the ledger directory. The record SHALL contain only an unfinished move and the number of launches in a row that ended while the ledger was being opened. A record that cannot be read SHALL be treated as absent.

#### Scenario: Launching with a ledger of the previous version

- **GIVEN** a ledger of schema version 1 with orders and photos
- **WHEN** the app launches
- **THEN** the ledger is upgraded, the check passes, and the normal interface shows the same orders and photos

#### Scenario: The first launch after an installation

- **GIVEN** a device without a ledger and without any file of an earlier version
- **WHEN** the app launches
- **THEN** an empty ledger is created and the normal interface appears

#### Scenario: The ledger is missing on a device that was used before

- **GIVEN** `BuyLedger-migration-state.json` or `BuyLedger.store` exists and the shared database does not exist
- **WHEN** the app launches
- **THEN** the blocking screen states that the ledger is missing, no database is created, and no file is deleted

#### Scenario: The launch record cannot be read

- **GIVEN** a launch record that is not valid, and a usable ledger
- **WHEN** the app launches
- **THEN** the normal interface appears with the ledger

---
### Requirement: A ledger that cannot be used blocks the normal interface

When the ledger cannot be used, the iOS app SHALL keep the database files and the photos unchanged and SHALL show a blocking screen instead of any ledger screen or navigation element. The screen SHALL state the reason and what the user can do next, without naming a database technology. It SHALL NOT suggest deleting the app. The offered actions SHALL depend on the reason as listed in the example below, with a retry listed before a move. The screen SHALL NOT offer to move the ledger aside when an upgrade did not complete, because the ledger is then intact.

After three launches in a row have ended while the ledger was being opened, the app SHALL NOT open the ledger by itself and SHALL show the blocking screen. A retry SHALL open the ledger once more. When a retry fails for the same reason, the screen SHALL state that the action did not finish. A launch that opens the ledger and passes the check SHALL reset the count.

#### Scenario: An upgrade does not complete

- **GIVEN** a ledger of schema version 1 and no free space for the upgrade
- **WHEN** the app launches
- **THEN** the blocking screen states that the ledger is not damaged and offers only a retry, and the database file still has schema version 1

#### Scenario: Retrying after the cause is gone

- **GIVEN** the blocking screen is shown because the upgrade did not complete, and there is free space again
- **WHEN** the user retries
- **THEN** the ledger is upgraded and the normal interface appears

#### Scenario: A damaged ledger

- **GIVEN** the shared database file is truncated
- **WHEN** the app launches
- **THEN** the blocking screen is shown, no order list and no navigation element appears, and the files are unchanged

#### Scenario: Three interrupted launches

- **GIVEN** three launches in a row ended while the ledger was being opened
- **WHEN** the app launches again
- **THEN** the ledger is not opened, and the blocking screen offers a retry and a move

##### Example: reasons and actions

| Reason | Offered actions |
| ------ | --------------- |
| The upgrade did not complete | retry |
| The ledger was not opened this time | retry, move aside |
| Three interrupted launches in a row | retry, move aside |
| The ledger is damaged or lost its content | move aside |
| The ledger was written by a newer version | move aside |
| An empty ledger could not be created | retry |

---
### Requirement: A ledger is moved aside only after confirmation and is kept

Moving the ledger aside SHALL require explicit confirmation, and SHALL require authentication first while app lock is on. The confirmation SHALL state that the files and the photos are kept under another name and that the app starts with an empty ledger. The app SHALL write the target and the reason to the launch record before it moves anything, SHALL rename the whole ledger directory to a directory named by the UTC time under `LedgerMovedAside/` in Application Support, and SHALL then create an empty ledger. It SHALL NOT open the database that is moved and SHALL NOT delete any of its files. An interrupted move SHALL be completed with the same target at the next launch before a database is opened. When the user retries before the directory was moved, the app SHALL cancel the recorded move and open the original ledger.

#### Scenario: Confirming the move

- **GIVEN** the blocking screen for a damaged ledger with two photos
- **WHEN** the user confirms the move
- **THEN** the database files and both photos are in a new directory under `LedgerMovedAside/` with unchanged contents, and the app shows an empty ledger

#### Scenario: Cancelling the confirmation

- **WHEN** the user chooses the move and cancels the confirmation
- **THEN** no file has changed and the blocking screen stays

#### Scenario: The move is interrupted

- **GIVEN** the app was terminated after the target was recorded and before the directory was moved
- **WHEN** the app launches again
- **THEN** the directory is moved to the recorded target before a database is opened, and only one directory exists under `LedgerMovedAside/`

#### Scenario: Retrying instead of continuing a move that did not start

- **GIVEN** a recorded move whose directory could not be renamed, and a ledger that can be opened again
- **WHEN** the user retries
- **THEN** the original ledger is opened and the recorded move is removed

---
### Requirement: Files of the removed SwiftData store are deleted after the ledger is confirmed usable

The iOS app SHALL delete the files that earlier versions left in Application Support, as listed in the example below. It SHALL delete them only in a launch that opened an existing ledger, passed the quick integrity check and found at least one order, and only while no ledger is moved aside under `LedgerMovedAside/` and no move is unfinished. When one of these conditions does not hold, it SHALL NOT delete any of them. The deletion SHALL run after the normal interface is available and SHALL NOT delay it. It SHALL match only the listed names directly inside Application Support, and SHALL NOT delete any other file. When one item cannot be deleted, the app SHALL record the failure, SHALL continue with the next item and SHALL try again at the next launch. The user SHALL NOT be notified.

#### Scenario: Files are deleted after the upgrade

- **GIVEN** a device with a usable ledger that contains orders, a SwiftData store, cold backups, a ledger moved aside by an earlier version and both state files
- **WHEN** the app launches
- **THEN** all of these files are deleted, and the ledger, its photos and every other file in Application Support are unchanged

#### Scenario: The ledger cannot be used

- **GIVEN** the same files and a ledger that fails its integrity check or cannot be upgraded
- **WHEN** the app launches
- **THEN** none of the files is deleted

#### Scenario: The ledger has no orders

- **GIVEN** the same files and a usable ledger without orders
- **WHEN** the app launches
- **THEN** none of the files is deleted

#### Scenario: A ledger was moved aside by this version

- **GIVEN** the same files, a directory under `LedgerMovedAside/` and a usable ledger with one order
- **WHEN** the app launches
- **THEN** none of the files is deleted

#### Scenario: One item cannot be deleted

- **GIVEN** the cold backup directory cannot be deleted
- **WHEN** the deletion runs
- **THEN** the other listed files are deleted, the failure is recorded, the app stays usable, and the next launch tries again

##### Example: listed names

| Item | Names |
| ---- | ----- |
| SwiftData store | `BuyLedger.store`, `BuyLedger.store-wal`, `BuyLedger.store-shm` |
| Older SwiftData store | `default.store`, `default.store-wal`, `default.store-shm` |
| External storage of both stores | `.BuyLedger_SUPPORT/`, `.default_SUPPORT/` |
| Quarantined stores | `Recovered-<positive integer>/` |
| Cold backups | `MigrationBackups/` |
| Ledgers moved aside by 3.0.0 (432) or earlier | directories whose name starts with `BuyLedger-shared-retired-` |
| State files | `BuyLedger-migration-state.json`, `BuyLedger-migration-sequence.json` |

---
### Requirement: A ledger that cannot be used is recorded without personal content

When the ledger cannot be used at launch, both platforms SHALL record the reason and, when an error caused it, the type of that error, also in release builds: on iOS as a fault-level entry of the unified logging system, and on Android in the system log. The entry SHALL NOT contain file paths, error messages, order content, names or amounts. On iOS, an upload to crash reporting SHALL go through an injectable client, and SHALL happen only after crash reporting has been configured and the user has allowed the collection of records. The Android app SHALL write these failures to the system log only and SHALL NOT send them with its crash reports.

#### Scenario: A failure in a release build of the iOS app

- **WHEN** the ledger cannot be opened in a release build of the iOS app
- **THEN** a fault-level entry names the reason and the error type and contains no file path

#### Scenario: A failure in a release build of the Android app

- **WHEN** a release build of the Android app finds at launch that the ledger is damaged or cannot be opened
- **THEN** the system log has an entry with the reason and the error type, and the entry contains no content of the ledger

#### Scenario: Crash reporting is not configured yet

- **GIVEN** the iOS app
- **WHEN** the ledger cannot be opened before crash reporting is configured
- **THEN** no call to crash reporting is made until it has been configured, and none is made without consent

## REMOVED Requirements

### Requirement: Persistence bootstrap failure preserves existing store files

**Reason**: It describes the SwiftData store, which is removed.
**Migration**: "A ledger that cannot be used blocks the normal interface" keeps the files unchanged.

---
### Requirement: A single production container is resolved once per process

**Reason**: It describes the SwiftData store, which is removed.
**Migration**: `shared-ledger-database` "One handle owns the database connection and can be closed and reopened" defines how the database is opened.

---
### Requirement: Degraded launch blocks the normal interface

**Reason**: It describes the SwiftData store, which is removed.
**Migration**: "A ledger that cannot be used blocks the normal interface" replaces it.

---
### Requirement: Store quarantine requires explicit confirmation and moves rather than deletes

**Reason**: It describes the SwiftData store, which is removed.
**Migration**: "A ledger is moved aside only after confirmation and is kept" replaces it.

---
### Requirement: Persistence bootstrap failure is recorded as a fault-level diagnostic

**Reason**: It describes the SwiftData store, which is removed.
**Migration**: "A ledger that cannot be used is recorded without personal content" replaces it.
