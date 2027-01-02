## ADDED Requirements

### Requirement: The iOS launch opens, upgrades and checks the ledger before the normal interface

On launch, the iOS app SHALL finish an interrupted move of the ledger, SHALL open the existing shared database and upgrade it to the schema version of the app, and SHALL run a quick integrity check before the normal interface appears. A database with an older schema version SHALL pass a quick integrity check before it is upgraded. After the check has passed, it SHALL clean up photo files that no order uses. The app SHALL create an empty ledger only when the database is reported as missing, none of the files listed in "Files of the removed SwiftData store are deleted after the ledger is confirmed usable" exists, and the launch record does not show that a ledger was opened before, or when the user confirmed to start with an empty ledger as defined by "A ledger is moved aside only after confirmation and is kept". Otherwise, when the database is missing and such a file exists, the record shows that a ledger was opened before, or the record cannot be read, the app SHALL treat the ledger as lost, SHALL NOT create a database and SHALL NOT delete any file.

The app SHALL keep a launch record outside the ledger directory. The record SHALL contain only an unfinished move, the number of launches in a row that ended while the ledger was being opened, whether a ledger was opened before, whether the user confirmed to start with an empty ledger, and the state of the files of the removed SwiftData store. Changing one of these values SHALL keep the others. The app SHALL record that a ledger was opened before it reports that the ledger can be used, and SHALL report the ledger as usable even when that value cannot be written. When the record cannot be read, the app SHALL decide from the files on the device, SHALL start counting again, and SHALL write a new record that keeps the files of the removed SwiftData store and shows that a ledger was opened before.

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

#### Scenario: The ledger disappears after the earlier files were deleted

- **GIVEN** no file of an earlier version, a launch record that shows that a ledger was opened before, and no ledger directory
- **WHEN** the app launches
- **THEN** the blocking screen states that the ledger is missing, and no database is created

#### Scenario: A damaged ledger of the previous version

- **GIVEN** a ledger of schema version 1 with a damaged page that belongs to neither migration table
- **WHEN** the app launches
- **THEN** the ledger is reported as damaged and is not upgraded, and its schema version is still 1

#### Scenario: The ledger database is missing but photos remain

- **GIVEN** no file of an earlier version, no shared database, and a photo file in the photo directory
- **WHEN** the app launches
- **THEN** the blocking screen states that the ledger lost its content, no database is created, and the photo file is unchanged

#### Scenario: The launch record cannot be read and the ledger is missing

- **GIVEN** a launch record that is not valid, no file of an earlier version, and no ledger directory
- **WHEN** the app launches twice and the user chooses no action
- **THEN** the blocking screen states both times that the ledger is missing, and no database is created

#### Scenario: The launch record cannot be read

- **GIVEN** a launch record that is not valid, a usable ledger with orders and all their photos, and a SwiftData store
- **WHEN** the app launches three times
- **THEN** the normal interface appears with the ledger each time, and the SwiftData store is not deleted

---
### Requirement: A ledger that cannot be used blocks the normal interface

When the ledger cannot be used, the iOS app SHALL NOT repair or replace the database files and the photos, SHALL NOT move or upgrade them until the user chooses an action, SHALL NOT delete them, and SHALL show a blocking screen instead of any ledger screen or navigation element. The screen SHALL state the reason and what the user can do next, without naming a database technology. It SHALL NOT suggest deleting the app. The reasons and the actions that each of them offers SHALL be defined once in the shared code for both platforms, as listed in the example below, with a retry listed before a move; only iOS reports a launch record that cannot be written. The screen SHALL NOT offer to move the ledger aside when an upgrade did not complete, because the check before the upgrade found no damage, and SHALL state that the update of the ledger did not complete without calling the ledger damaged.

The app SHALL count the launches in a row that ended after the app began to open an existing database file and before it reported whether the ledger can be used, which includes the upgrade, the integrity check and the cleanup of photos. The app SHALL write the count before it opens the ledger. When no database file exists, the app SHALL NOT count the launch and SHALL NOT apply this limit. After three such launches, the app SHALL NOT open the ledger by itself and SHALL show the blocking screen with a retry above a move. A retry SHALL count as well and SHALL open the ledger once more. Reporting whether the ledger can be used, with any result, and a completed move SHALL reset the count; the count SHALL be reset before or together with the record of that move. When the count cannot be read or written, the app SHALL open the ledger as usual. An unfinished move SHALL be completed first, whatever the count is. When a retry fails for the same reason or a move does not complete, the screen SHALL state the actual reason and that the action did not finish, and SHALL announce that statement to screen readers each time. When a confirmed move did not move the directory, that statement SHALL also say that the next launch continues the move and, when a retry is offered, that the retry keeps the original ledger.

#### Scenario: An upgrade does not complete

- **GIVEN** a ledger of schema version 1 and no free space for the upgrade
- **WHEN** the app launches
- **THEN** the blocking screen states that the update of the ledger did not complete, does not call it damaged and offers only a retry, and the database file still has schema version 1

#### Scenario: Retrying after the cause is gone

- **GIVEN** the blocking screen is shown because the upgrade did not complete, and there is free space again
- **WHEN** the user retries
- **THEN** the ledger is upgraded and the normal interface appears

#### Scenario: A damaged ledger

- **GIVEN** the shared database file is truncated
- **WHEN** the app launches
- **THEN** the blocking screen is shown, no order list and no navigation element appears, and no file is moved, replaced or deleted

#### Scenario: Three interrupted launches

- **GIVEN** three launches in a row ended while the ledger was being opened
- **WHEN** the app launches again
- **THEN** the ledger is not opened, and the blocking screen offers a retry and a move

#### Scenario: The count cannot be written

- **GIVEN** a usable ledger with orders, no file of an earlier version, and a launch record that cannot be written
- **WHEN** the app launches
- **THEN** the normal interface appears with the ledger

#### Scenario: A move is unfinished after three interrupted launches

- **GIVEN** a count of three and a recorded move that was interrupted
- **WHEN** the app is launched
- **THEN** the move is completed with the recorded target, and the app shows an empty ledger

#### Scenario: The move finished but the count remains

- **GIVEN** a count of three, and the recorded target directory and a new database file at the original location both exist
- **WHEN** the app is launched
- **THEN** the new ledger is opened without asking

#### Scenario: No ledger exists

- **GIVEN** a count of three and no database file and no photo file
- **WHEN** the app is launched
- **THEN** the app follows the rules for a missing ledger, and the screen does not state that the app was interrupted

##### Example: reasons and actions

| Reason | Offered actions |
| ------ | --------------- |
| The upgrade did not complete | retry |
| The ledger was not opened this time | retry, move aside |
| Three interrupted launches in a row | retry, move aside |
| The ledger is damaged or lost its content | retry, move aside |
| The ledger is missing | start with an empty ledger |
| The ledger was written by a newer version | move aside |
| An empty ledger could not be created | retry |
| The launch record could not be written while earlier files have to be kept | retry |

---
### Requirement: A ledger is moved aside only after confirmation and is kept

Moving the ledger aside SHALL require explicit confirmation, and SHALL require authentication first while app lock is on. The confirmation SHALL state that the original files and photos stay on the device and are not deleted, that the original orders do not appear in the new ledger, and that they cannot be brought back in the app; when the ledger is missing, it SHALL state only that the app starts with an empty ledger. The app SHALL write the target and the reason to the launch record before it moves anything, SHALL rename the whole ledger directory to a directory named by the UTC time under `LedgerMovedAside/` in Application Support, and SHALL then create an empty ledger. It SHALL NOT open the database that is moved and SHALL NOT delete any of its files. An interrupted move SHALL be completed with the same target at the next launch before a database is opened. When the recorded target and a database at the original location both exist, the move is complete, and the app SHALL open the ledger even when the record cannot be cleared. When the user retries before the directory was moved, the app SHALL cancel the recorded move, and SHALL NOT open the ledger when the record cannot be cleared or the change was not written to the storage device. The target and the mark that keeps the files of the removed SwiftData store SHALL be written together, and clearing the recorded move SHALL keep that mark. When the ledger is missing, with or without its directory, the app SHALL NOT record a target after the confirmation; it SHALL write only the confirmation and that mark and SHALL then create an empty ledger without creating a moved directory. Confirming a move or a start with an empty ledger SHALL be recorded before anything is moved or created, and SHALL stay in effect while a move is recorded and until a ledger is reported as usable; while it is in effect, a missing database SHALL be created without asking again. Cancelling a recorded move SHALL also withdraw it. When it cannot be recorded, nothing SHALL be moved or created, and the screen SHALL state that the action did not finish. On iOS, the confirmation SHALL be written together with the target and that mark.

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

#### Scenario: The directory could not be moved

- **GIVEN** the ledger could not be opened this time, the user confirmed the move, and the directory could not be renamed
- **WHEN** the blocking screen appears again
- **THEN** it states that the next launch continues the move and that a retry keeps the original ledger, and announces this to screen readers

#### Scenario: The recorded move cannot be cancelled

- **GIVEN** a recorded move whose directory could not be renamed, and a launch record that cannot be written
- **WHEN** the user retries
- **THEN** the ledger is not opened, and the blocking screen states that the action did not finish

#### Scenario: The record of a completed move remains

- **GIVEN** the directory was moved, an empty ledger was created, and the app was terminated before the record was cleared
- **WHEN** the user adds an order after the next launch and launches the app again
- **THEN** the ledger with that order is shown, and nothing is moved

#### Scenario: The empty ledger is not created completely after the confirmation

- **GIVEN** the user confirmed a move, or to start with an empty ledger, and creating the database failed and left an empty file
- **WHEN** the user retries, or launches the app again
- **THEN** the empty ledger is created without stating that the ledger is missing and without another confirmation

#### Scenario: Starting again when no ledger directory exists

- **GIVEN** the blocking screen for a missing ledger, and no ledger directory
- **WHEN** the user confirms, the launch record cannot be written after the empty ledger was created, and the user adds an order and launches the app again
- **THEN** the ledger with that order is shown, and `LedgerMovedAside/` has no new directory

---
### Requirement: Files of the removed SwiftData store are deleted after the ledger is confirmed usable

The iOS app SHALL delete the files that earlier versions left in Application Support, as listed in the example below. A launch confirms the ledger when it opened an existing ledger, passed the quick integrity check, found at least one order, and found every photo file that the orders refer to. The app SHALL record the first launch that confirms the ledger and SHALL delete the files only in a later launch that confirms it again.

When listed files exist and the ledger has no orders, is missing or lost its content, or the user moves the ledger aside, the app SHALL record that the files are kept, and SHALL NOT delete them in any later launch, because they can be the only copy of the data. The app SHALL decide this and write the mark before it reports that the ledger can be used. When listed files exist, the ledger has no orders and the mark cannot be written, the app SHALL show the blocking screen with a retry instead of the normal interface. A launch that does not confirm the ledger for another reason SHALL NOT delete any of them.

The deletion SHALL run after the normal interface is available and SHALL NOT delay it. It SHALL match only the listed names directly inside Application Support, and SHALL NOT delete any other file. When one item cannot be deleted, the app SHALL record the failure, SHALL continue with the next item and SHALL try again at the next launch. The user SHALL NOT be notified.

#### Scenario: The first launch after the upgrade

- **GIVEN** a device with a usable ledger that contains orders and all their photos, a SwiftData store, cold backups, a ledger moved aside by an earlier version and both state files
- **WHEN** the app launches for the first time with this version
- **THEN** the ledger is upgraded, and none of the files is deleted

#### Scenario: The second launch

- **GIVEN** the same device after that launch
- **WHEN** the app launches again and confirms the ledger
- **THEN** all of these files are deleted, and the ledger, its photos and every other file in Application Support are unchanged

#### Scenario: The ledger cannot be used

- **GIVEN** the same files and a ledger that fails its integrity check or cannot be upgraded
- **WHEN** the app launches
- **THEN** none of the files is deleted

#### Scenario: The ledger has no orders at first

- **GIVEN** the same files and a usable ledger without orders
- **WHEN** the app launches, the user adds an order, and the app launches three more times
- **THEN** none of the files is deleted

#### Scenario: The mark cannot be written

- **GIVEN** the same files, a usable ledger without orders, and a launch record that cannot be written
- **WHEN** the app launches
- **THEN** the blocking screen offers a retry and no order can be added, and after the record can be written again, a retry shows the normal interface and none of the files is deleted in later launches

#### Scenario: A photo file is missing

- **GIVEN** the same files and a usable ledger with an order whose photo file does not exist
- **WHEN** the app launches twice
- **THEN** none of the files is deleted

#### Scenario: The user moved the ledger aside

- **GIVEN** the same files, and the user confirmed moving the ledger aside with this version
- **WHEN** the user adds an order and the app launches twice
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
| State files | `BuyLedger-migration-state.json`, `BuyLedger-migration-sequence.json`, and files whose name starts with `BuyLedger-migration-state-unreadable-` and ends with `.json` |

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
