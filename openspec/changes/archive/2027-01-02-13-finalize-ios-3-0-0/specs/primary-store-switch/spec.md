## Purpose

定義共用帳本資料庫成為 iOS 主要資料來源的規則：何時切換、沒有切換時擋住介面、帳本寫入的唯一入口與順序、舊 store 的退役與依使用者要求重新匯入、遷移紀錄讀不到時的出口，以及資料庫打不開時的處置。不涵蓋匯入、清空與移開的步驟 (見 `legacy-store-import`)，也不涵蓋各階段的進場條件 (見 `kmp-migration-governance`)。

## RENAMED Requirements

FROM: ### Requirement: The primary store is fixed by a build constant
TO: ### Requirement: The primary store is decided by the migration state

## ADDED Requirements

### Requirement: SwiftData is opened only for a pending legacy import

Builds of version 3.0.0 and later SHALL NOT write ledger data to the SwiftData store; the only changes to SwiftData files they SHALL allow are the schema migration that opening the store performs during an import and the move of these files to a recovery directory that the user confirms. The app SHALL decide the launch path before it opens SwiftData, and SHALL open SwiftData at most once per launch. The only exception to that order is the count of the SwiftData orders after the user confirmed continuing although the migration state file cannot be read, as stated in "A launch that cannot read its migration records still has an exit".

On a device that an earlier build switched, that is, one whose migration state records the shared database as the primary store and whose shared database records a time at which both stores were known to be equal, a build without the write-back SHALL record the time the write-back stopped, the retirement of the legacy store and the date up to which the legacy store holds data before the root screen appears. It SHALL do so whenever that record is missing or is older than the recorded switch, the rollback landing or the last time at which both stores were known to be equal, because only a build with the write-back updates that time after the retirement. The recorded retirement SHALL be later than all of these. A device without a SwiftData store file SHALL record no retirement, except that a device whose retirement is already recorded SHALL record it again after a choice on the recovery screen. It SHALL write the three values in one atomic write of the migration state file, SHALL then write the same values in one transaction of the migration metadata of the shared database that also deletes the statistics of the shadow period, and only then SHALL delete the persisted write sequences. When the migration state file cannot be written, the app SHALL show a blocking screen that offers only a retry; when only the migration metadata cannot be written, the app SHALL show the normal interface and SHALL write it at the next launch. The recorded data date SHALL be the write-back stop time when the persisted write intent sequence and the applied sequence are equal, no different result is unresolved and no rollback landing was left unfinished. Otherwise, also when the sequence file is missing, it SHALL be the last time at which both stores were known to be equal, which is the later of the completed import, the last matching comparison or alignment and the compared switch, and the app SHALL record a `legacyStoreBehind` issue with the reason; an issue that is already recorded with the same reason SHALL NOT be recorded again.

When the state file is missing, the app SHALL rebuild it from the migration metadata. On launch without a recorded switch, the app SHALL decide in this order after an unfinished move of the shared database was finished: when a retired legacy store is recorded and no rollback landing was recorded after the retirement, the app SHALL NOT open SwiftData or import, as stated in "A retired legacy store is imported again only at the user's request"; otherwise, when the SwiftData store file does not exist, the device SHALL count as a new installation; otherwise the app SHALL run the switch procedure, which records the retirement of the legacy store together with the switch. On a new installation the app SHALL create the shared database when none exists, SHALL record in it that no legacy data exists, SHALL then record the shared database as the primary store without a retirement, and SHALL NOT open SwiftData, write a cold backup or run an import. When the shared database of such a device already has orders, the app SHALL let the user choose first, as defined by "The switch happens only when both stores match"; when it cannot be created, only a retry SHALL be offered; when it cannot be opened or fails its quick integrity check, the blocking screen SHALL offer the actions of "A shared database that cannot be opened blocks the normal interface". The legacy data state reported to the shared presentation layer SHALL be absent, pending import or imported accordingly. The SwiftData schema versions and the read code used by the import SHALL remain until a later change removes SwiftData.

#### Scenario: Writing after the write-back stopped

- **GIVEN** a device whose legacy store is recorded as retired
- **WHEN** the user creates, edits and removes an order
- **THEN** no write reaches the SwiftData store, its dataset checksum is the same before and after, and the shared database contains the result

#### Scenario: The legacy store is retired when the write-back stops

- **GIVEN** a device that switched under an earlier build
- **WHEN** the first build without the write-back launches
- **THEN** before the root screen appears, the migration state file and the migration metadata both record the write-back stop time, the retirement time and the data date

#### Scenario: The retirement cannot be recorded

- **GIVEN** a device that switched under an earlier build and whose migration state file cannot be written
- **WHEN** the first build without the write-back launches, writing becomes possible, and the user retries
- **THEN** the launch shows a blocking screen that offers only a retry and changes no record, and the retry records the retirement and shows the order list

#### Scenario: The write-back was behind when it stopped

- **GIVEN** a switched device whose persisted write intent sequence and applied sequence differ and whose last matching comparison was on 2027-02-27
- **WHEN** the first build without the write-back launches on 2027-03-01
- **THEN** the legacy store is recorded as retired and its data date is 2027-02-27

#### Scenario: An outdated retirement is recorded again

- **GIVEN** a device that was retired, ran a build with the write-back again after a new switch, and then launches a build without the write-back
- **WHEN** the app launches
- **THEN** the retirement time and the data date are recorded again and are later than the recorded switch

#### Scenario: Upgrading again after a build that writes back

- **GIVEN** a retired device on which a build with the write-back ran 40 days later, aligned both stores, wrote an alignment backup and recorded order B0001
- **WHEN** a build without the write-back launches
- **THEN** the write-back stop time, the retirement time and the data date are recorded again, order B0001 is in the order list, and the alignment backup still exists

#### Scenario: A lost state file keeps the retirement

- **GIVEN** a retired device whose migration state file has been deleted
- **WHEN** the app launches
- **THEN** the state file is rebuilt from the migration metadata, the legacy store counts as retired, and no import runs

#### Scenario: A new installation

- **GIVEN** no SwiftData store file, no recorded switch and no recorded retirement
- **WHEN** the app launches for the first time
- **THEN** no SwiftData store file and no cold backup directory are created, no import runs, the shared database is the primary store, no retirement is recorded, and the legacy data state is absent

#### Scenario: A device restored from a backup made before the switch

- **GIVEN** a V19 SwiftData store file with orders and photos, no recorded switch and no recorded retirement
- **WHEN** a 3.0.0 build launches
- **THEN** the import and the switch complete before the root screen appears, the order count and photo count in the shared database equal those in the SwiftData store, and the legacy store is recorded as retired

### Requirement: A retired legacy store is imported again only at the user's request

When the migration state does not record the shared database as the primary store and records a retired legacy store with no rollback landing after the retirement, the app SHALL NOT open SwiftData or import automatically. After the app lock, when enabled, has been unlocked, the app SHALL show a recovery screen that offers to start with an empty ledger or to import the legacy store again, and that states the recorded date up to which the legacy store holds data. When the SwiftData store file no longer exists, the screen SHALL state so and SHALL offer only to start with an empty ledger. Either choice SHALL require explicit confirmation. A shared database that is empty and intact SHALL be used for either choice; any other one SHALL first be moved aside, except as stated below for importing again.

Starting with an empty ledger SHALL record in the empty shared database that the ledger was started empty, and only then record the shared database as the primary store, without importing. Importing again SHALL first check that the free space is at least three times the size of the SwiftData store with its write-ahead log and write a landing backup of the store, and SHALL change nothing else when either fails. It SHALL then import the legacy store into an empty shared database, compare both stores and record the switch. A shared database whose import completed and whose switch was not recorded SHALL be kept and only compared; a partly imported one, and one whose data differs from the legacy store in that comparison, SHALL be moved aside before the import, because it may hold orders that exist nowhere else. Both choices SHALL record the switch and the retirement again, with the same data date, in one atomic write of the migration state and then in the migration metadata. After an interruption the app SHALL show the recovery screen again until that write has happened. When a confirmed move of the shared database has not finished, the app SHALL finish it before it shows the recovery screen. Neither choice SHALL delete a moved-aside shared database directory or the order photos inside it.

#### Scenario: A retired device without a primary shared database

- **GIVEN** a retired device whose shared database was moved aside
- **WHEN** the app launches
- **THEN** the recovery screen is shown, no order list appears, and the SwiftData store is not opened

#### Scenario: Starting with an empty ledger

- **GIVEN** the recovery screen
- **WHEN** the user confirms starting with an empty ledger
- **THEN** the normal interface shows an empty ledger, and the moved-aside directory and its photos still exist

#### Scenario: Importing the legacy store again

- **GIVEN** the recovery screen on a device whose recorded data date is 2027-03-01
- **WHEN** the user confirms importing the legacy store again
- **THEN** the confirmation stated beforehand that the data ends on 2027-03-01, the shared database contains the legacy orders, and the legacy store is recorded as retired again

#### Scenario: Importing again is interrupted

- **GIVEN** the recovery screen on a retired device, and an app that was terminated after the user confirmed importing again and before the migration state was written
- **WHEN** the app launches again and the user confirms importing again
- **THEN** the launch shows the recovery screen without importing, a completed import is used again and only compared, a partly imported shared database is moved aside and kept, and the order list shows the legacy orders afterwards

#### Scenario: The legacy store file no longer exists

- **GIVEN** a retired device whose shared database was moved aside and whose SwiftData store file no longer exists
- **WHEN** the app launches and the user confirms starting with an empty ledger
- **THEN** the recovery screen offered only that choice, and the normal interface shows an empty ledger

#### Scenario: The app lock comes first

- **GIVEN** the app lock is enabled on a retired device whose shared database was moved aside
- **WHEN** the app launches
- **THEN** the unlock prompt appears before the recovery screen

### Requirement: A launch that cannot read its migration records still has an exit

When the migration state file exists but cannot be read, the app SHALL show a blocking screen, SHALL NOT change that file or either database, and SHALL offer a retry and to continue with the data on this device. The app SHALL read the migration metadata of the shared database first, so that the confirmation can state which data will be used. Continuing SHALL require explicit confirmation, and SHALL keep the unreadable file under another name. The app SHALL write the new state completely and then exchange both files in one step. When either fails, the unreadable file SHALL keep its name, no shared database directory SHALL be moved, and the same reason SHALL be shown again as not completed. When the metadata records the shared database as the primary store or a valid retirement, the app SHALL rebuild the migration state from it and SHALL change nothing else, so that a switched device opens the shared database and a retired legacy store is not imported. When it records neither or cannot be read, and a SwiftData store file exists, the app SHALL move the shared database aside, import and switch in the same launch; in both cases the confirmation SHALL state that the SwiftData store may hold older data. The exception is a shared database that can be read and has orders while SwiftData has no order, cannot be opened or cannot be counted: it may hold the only copy of the orders, so the app SHALL NOT move it aside. The app SHALL first record that a later rebuild has to move the shared database aside instead of clearing it, SHALL change nothing when that cannot be recorded, and SHALL then rebuild the migration state and decide the launch path as if the file were missing. When SwiftData has no order, the user then chooses as defined by "The switch happens only when both stores match"; when SwiftData cannot be opened or counted, the app shows the blocking screen that "A build from 3.0.0 on never shows the ledger from SwiftData" defines for that failure. In every other case the app SHALL decide the launch path as if the file were missing. When the migration state file cannot be written, the app SHALL show the blocking screen for an unavailable state file with a retry.

The app SHALL count a launch before it opens or moves the shared database and SHALL reset the count only when that finished. After three consecutive launches that did not finish it, the app SHALL NOT open the shared database and SHALL show a blocking screen, whose exits are defined by "A build from 3.0.0 on never shows the ledger from SwiftData" before the switch and by "A shared database that cannot be opened blocks the normal interface" after it. The skipped launch SHALL NOT reset the count. Within one launch, each decision that changes a file SHALL run at most once, and once more for each retry that the user requests.

Every blocking screen except the one for a newer migration state SHALL offer at least one action and SHALL show the order count of the shared database and, unless the legacy store is retired or its file does not exist, that of the SwiftData store; a count that cannot be read SHALL be marked as unavailable. An action SHALL be ignored when the reason for the blocking screen changed after the action was offered.

#### Scenario: The migration state file cannot be read on a retired device

- **GIVEN** a retired device whose migration state file exists and cannot be read, and a shared database that opens
- **WHEN** the user confirms continuing with the data on this device
- **THEN** the unreadable file is kept under another name, the migration state is rebuilt from the migration metadata, the order list shows the orders of the shared database, and SwiftData is not opened

#### Scenario: Continuing while only the shared database has orders

- **GIVEN** a migration state file that cannot be read, a shared database with orders and a completed import that records neither a switch nor a retirement, and a SwiftData store without orders
- **WHEN** the user confirms continuing with the data on this device
- **THEN** the shared database is not moved aside, nothing is imported, and the blocking screen shows both order counts and lets the user restore from the shared database

#### Scenario: Neither record can be read

- **GIVEN** a migration state file and a shared database that cannot be read, and a SwiftData store with orders
- **WHEN** the app launches
- **THEN** the blocking screen appears, no import runs before the user confirms, and the confirmation states that the SwiftData store may hold older data

#### Scenario: Opening the shared database keeps terminating the app

- **GIVEN** the last three launches were terminated while the shared database was opened
- **WHEN** the app launches two more times without a retry
- **THEN** both launches show the blocking screen without opening the shared database

#### Scenario: Two windows offer different actions

- **GIVEN** two windows that show the same blocking screen
- **WHEN** the user retries in one window, the reason changes, and the user then confirms the earlier action in the other window
- **THEN** the earlier action has no effect

## MODIFIED Requirements

### Requirement: Every ledger write passes through one ledger writer

Every write that changes orders, campaigns, campaign reminder links or reference data SHALL pass through one ledger writer. The ledger writer SHALL perform one write at a time, in the order in which the writes arrive, and the data module SHALL offer other modules no way to perform such a write without it. Bulk import, clearing, migration records and the cached currency metadata SHALL keep their own entry points. After the write the ledger writer SHALL report whether the shared database changed, and readers SHALL be told that the data changed only after that write was committed and before the next write starts. No platform SHALL attach a write-back to another store, and the ledger writer SHALL persist no sequence and SHALL provide no exclusive section.

Cancelling the caller SHALL NOT stop a requested write, and the caller SHALL receive the actual result. An unexpected failure of one write SHALL be reported to its caller and SHALL NOT keep later writes from running. While the shared database is closed, a write SHALL fail with the unavailable failure without waiting. When the app moves to the background while writes are pending, it SHALL request background execution time to finish them, including the writes that a closed shared store has started.

#### Scenario: Two concurrent writes from different callers

- **WHEN** two writes are started at the same time from different shared stores
- **THEN** their shared database transactions run one after the other and the final dataset checksum equals the checksum of the same operations run in commit order

#### Scenario: Saving an order on iOS

- **WHEN** an order is saved on iOS
- **THEN** no write to SwiftData is made, and no write sequence is persisted

#### Scenario: A write that changes nothing

- **GIVEN** an order `A0001`
- **WHEN** another order with the identifier `A0001` is created
- **THEN** the caller receives the identifier collision, and no reader is told that the data changed

#### Scenario: The caller is cancelled

- **GIVEN** a save of order `A0001` that waits for another write to finish
- **WHEN** the caller of the save is cancelled
- **THEN** `A0001` is committed once, and the caller receives the success of the save

#### Scenario: One write ends with an unexpected exception

- **GIVEN** a write whose transaction raises an unexpected exception, or a cancellation exception although nothing was cancelled
- **WHEN** another write follows
- **THEN** the first caller receives a save failure, and the second write is committed

#### Scenario: Writing while the shared database is closed

- **GIVEN** a closed shared database
- **WHEN** an order is saved
- **THEN** the save fails with the unavailable failure without waiting

### Requirement: A build from 3.0.0 on never shows the ledger from SwiftData

The app SHALL show ledger screens only while the shared database is the primary store. While a legacy store is waiting for import and the switch has not completed, the app SHALL show a blocking screen that states that the data migration has not finished, the reason, and that the data is still on this device; it SHALL offer a retry and an entry to the migration status screen, and SHALL NOT show any ledger screen. The screen SHALL NOT suggest installing an earlier build, because an App Store installation cannot return to one. SwiftData that is waiting for import and cannot be opened SHALL keep its recovery screen with its recovery action.

When the switch ended because the orders of SwiftData cannot be read or the cold backup cannot be written, the screen SHALL also offer to continue with an empty database. After a confirmation the app SHALL move the SwiftData store files to a recovery directory without deleting them and SHALL ask the user to start the app again, which then counts as a new installation. When the switch ended because the shared database cannot be read or written, or because its records state that it already is the primary store, the screen SHALL also offer to move the shared database aside, as defined by "A shared database that cannot be opened blocks the normal interface".

A retry SHALL decide again from the current state of the files and SHALL finish the move of the shared database, the import and the switch in the same launch when nothing prevents them. A retry that the user requests SHALL pass the limit of failed imports, the limit of unfinished imports and the limit of kept copies once; an automatic attempt SHALL NOT pass them. The retry SHALL NOT reset a count: a failure adds to it, and only a success resets it. The count of interrupted launches SHALL be reset only after the action that the retry started has finished, and a retry that opens the shared database SHALL be counted before it does so. While the app is blocked, no import or rebuild SHALL run outside the launch preparation. The migration status screen that is opened from the blocking screen SHALL show the same reason and the record counts that can be read, SHALL change neither store by being opened, and SHALL require unlocking the app first when the app lock is enabled. A recheck on it SHALL be the same as a retry.

When a legacy store is waiting for import and three launches in a row were interrupted while the shared database was opened, a retry SHALL keep the shared database under another name without opening it when SwiftData has orders. When SwiftData has no order or its orders cannot be counted, the retry SHALL open the shared database once instead, so that the user can choose as defined for an empty SwiftData store, and the screen SHALL also offer to move the shared database aside without opening it, so that a shared database that terminates the app whenever it is opened has an exit. When the shared database is the primary store or no migration state can be read, a retry SHALL open a shared database that was skipped because of interrupted launches once. Continuing with the data on this device is defined by "A launch that cannot read its migration records still has an exit". None of these actions SHALL delete or overwrite the ledger of either store.

#### Scenario: A retry succeeds

- **GIVEN** the blocking screen because of missing free space, and enough free space now
- **WHEN** the user retries, or requests a recheck on the migration status screen opened from it
- **THEN** the import and the switch run in the same launch, and the order list shows the orders of SwiftData

#### Scenario: The limit of failed imports is reached

- **GIVEN** a device whose import failed three times in a row
- **WHEN** the app launches and the user then retries
- **THEN** the launch shows the blocking screen without starting an import, and the retry starts one import

#### Scenario: Opening keeps terminating the app before the switch

- **GIVEN** a legacy store with 300 orders that is waiting for import, and three launches in a row that were terminated while the shared database was opened
- **WHEN** the user retries on the blocking screen
- **THEN** the shared database is kept under another name without being opened, the 300 orders are imported, and the order list shows them

#### Scenario: Opening keeps terminating the app and SwiftData has no order

- **GIVEN** the same three terminations, SwiftData without orders, and a shared database with 12 orders that can be opened now
- **WHEN** the user retries
- **THEN** the shared database is opened once, nothing is moved, and the blocking screen for an empty SwiftData store shows 0 and 12 orders

#### Scenario: Moving the shared database aside before the switch

- **GIVEN** the same three terminations and SwiftData without orders
- **WHEN** the user moves the shared database aside on the blocking screen
- **THEN** the shared database is kept under another name without being opened, and the order list is empty

#### Scenario: A retry is terminated

- **GIVEN** the blocking screen after three interrupted launches
- **WHEN** the user retries, the app is terminated before the retry has finished, and the app launches again
- **THEN** the blocking screen appears again without opening the shared database

#### Scenario: Retrying to open the primary store

- **GIVEN** three launches in a row that were terminated while the shared database was opened, a shared database that can be opened now, and a migration state that records it as the primary store or cannot be read
- **WHEN** the user retries on the blocking screen
- **THEN** the shared database is opened once, and the app continues as a launch without interruptions does

#### Scenario: SwiftData cannot be opened before the switch

- **GIVEN** SwiftData that is waiting for import and cannot be opened
- **WHEN** the app launches
- **THEN** the recovery screen of the SwiftData store appears, its recovery action can be used, and no ledger screen appears

#### Scenario: The legacy orders cannot be read during the switch

- **GIVEN** the blocking screen because of a switch that ended while the orders of SwiftData could not be read
- **WHEN** the user confirms continuing with an empty database and starts the app again
- **THEN** the SwiftData store files are kept in a recovery directory, and the launch is that of a new installation

#### Scenario: Opening the status screen from the blocking screen

- **GIVEN** the blocking screen because of a switch that was aborted for differences
- **WHEN** the user opens the migration status screen
- **THEN** it shows the same reason and the record counts of both stores, and neither store has changed

#### Scenario: The user continues with the data on this device

- **GIVEN** a blocking screen that offers to continue with the data on this device, no recorded switch and no recorded retirement, and SwiftData with 300 orders
- **WHEN** the user confirms
- **THEN** in the same launch the shared database is kept under another name, the import and the switch run, and the order list shows the 300 orders

### Requirement: The primary store is decided by the migration state

The primary ledger store SHALL be decided only by the migration state, and the app SHALL NOT have a build constant and SHALL NOT offer a user setting or remote configuration that changes it. Every write SHALL reach the shared database through the shared repositories and the ledger writer. The shared database SHALL be the primary store only while the migration state records it as the primary store and it has one of the three completion records: a completed import, the absence of legacy data, or an empty start. When the migration state does not record the shared database as the primary store, the app SHALL choose the launch path as stated in "SwiftData is opened only for a pending legacy import"; a rollback landing recorded after the retirement makes the legacy store current again, so the switch procedure runs. When the primary store was inferred as the shared database because its migration metadata could not be read, the app SHALL infer it again at the first launch or retry that can read the metadata, before any import or switch starts, and SHALL show the blocking screen when the new state cannot be written. The primary store SHALL be decided before the normal interface appears and SHALL NOT change while the app runs.

#### Scenario: Looking for a switch in the interface

- **WHEN** the settings screen and the migration status screen are inspected
- **THEN** neither offers a control that changes the primary store

#### Scenario: Upgrading again after a rollback

- **GIVEN** a retired device that was rolled back to 2.7.0, landed after the retirement, and recorded order `B0001` in SwiftData
- **WHEN** a 3.0.0 build launches
- **THEN** the switch procedure runs again, order `B0001` appears in the order list afterwards, and the legacy store is recorded as retired again

#### Scenario: An inferred primary store is confirmed later

- **GIVEN** a device that never switched, whose migration state file was lost and was inferred while the shared database could not be read
- **WHEN** the app launches after the migration metadata can be read again
- **THEN** SwiftData is recorded as the primary store before any other step runs, and every order that SwiftData holds is still there

### Requirement: The switch happens only when both stores match

The switch procedure SHALL run only for a legacy store that is waiting for import, before the root screen loads any data and while the preparing screen is shown. Before it starts, the app SHALL run the quick integrity check on an existing shared database; a damaged one SHALL be moved aside and kept so that a new import can fill a new database. When the limit of kept copies does not allow that, or the shared database is damaged and has orders while SwiftData has no order or its orders cannot be counted, the app SHALL NOT start the switch procedure and SHALL show the blocking screen defined by "A build from 3.0.0 on never shows the ledger from SwiftData"; for the limit, that screen SHALL state that too many copies are kept, and a retry by the user SHALL move the damaged database aside and switch in the same launch. The app SHALL complete the import if it has not completed and SHALL compare both stores by the dataset checksum, the per-record hashes, the control totals and the read results. When the import cannot start or fails, the app SHALL abort the switch. After every aborted switch the app SHALL show the same blocking screen with the reason. An aborted switch SHALL record a `primarySwitchAborted` issue when the shared database is open; when it is not open, the reason SHALL be shown on the blocking screen and the status screen and sent in the diagnostic summary only.

When both stores are equal, the app SHALL copy the cached currency metadata into the shared database unless the shared copy is newer, then write the migration state in one atomic write with the shared database as the primary store, as holding data that has not been landed, with the switch time and with the retirement of the legacy store, whose write-back stop time and data date are the switch time, then record the same switch time, the checksum and the same retirement in one transaction of the migration metadata, and use the shared database as the primary store. No state in which the switch is recorded without the retirement SHALL exist in the migration state file, except on a device without a SwiftData store file, which records no retirement. The switch time SHALL be later than every landing time recorded in the migration state and in the migration metadata, also when the device clock moved backwards. When the migration state can be neither written nor restored to its previous content, the app SHALL show the blocking screen for an unavailable state file, and a retry SHALL continue from the content that the file actually has. When the app launches with a recorded switch whose time is missing from the migration metadata or later than the one there, it SHALL write the recorded time and the recorded retirement to the migration metadata, provided that the shared database has one of the three completion records. When it records a switch and on every launch with a recorded switch, the app SHALL remove the attempt count, the backup name and the stop reason of an unfinished landing.

When the stores differ, the app SHALL record the differences, clear the shared database in place and import it again from SwiftData, and compare again; when they still differ, the app SHALL abort the switch and record the source checksum of the attempt. When the datasets are equal and only the read results or the control totals differ, the app SHALL abort the switch without rebuilding. After an aborted or interrupted switch, the app SHALL retry once on each cold launch and SHALL rebuild only when the SwiftData checksum differs from the recorded source checksum; a retry that the user requests SHALL rebuild once although the checksum is unchanged. The automatic retry SHALL stop after three consecutive import failures or five consecutive interruptions until the user retries.

When SwiftData has no order or its store file does not exist while the shared database has orders, the app SHALL NOT clear or import before the user has chosen on a blocking screen that shows the order count of each existing store. The screen SHALL offer to use the shared database only when it has one of the three completion records, because an incomplete one cannot replace the ledger. A shared database that fails the quick integrity check SHALL NOT be offered; the app SHALL show the blocking screen for an unreadable shared database instead, which offers a retry and moving the shared database aside after a confirmation. Using the shared database SHALL copy the cached currency metadata as the switch does, SHALL continue when that copy fails, and SHALL record the switch and the retirement of the legacy store without writing SwiftData. Because this choice compares nothing, the data date SHALL be the last time at which both stores were known to be equal, or otherwise the time of the empty start, and the choice SHALL change nothing and SHALL say so when neither time is recorded. A device without a SwiftData store file SHALL record no retirement. Continuing without restoring SHALL require a second confirmation and SHALL move the shared database aside and keep it, whether or not the SwiftData store file exists, before the procedure continues with a new shared database; no order and no photo SHALL be cleared. When SwiftData waits for import and the available capacity is not enough for that import, the app SHALL state how much is needed and SHALL change nothing. The preparing screen SHALL state from its start that the app has to stay open and SHALL NOT offer to skip.

#### Scenario: A clean switch

- **GIVEN** both stores are equal
- **WHEN** a build without the write-back launches for the first time on a device that has not switched
- **THEN** the switch and the retirement of the legacy store are recorded together in the migration state and in the migration metadata, and an order that exists only in the shared database afterwards is visible in the order list

#### Scenario: The stores cannot be reconciled

- **GIVEN** the stores still differ after rebuilding the shared database
- **WHEN** the switch procedure ends
- **THEN** a `primarySwitchAborted` issue is recorded, the blocking screen appears with a retry and an entry to the migration status screen, and no order list appears

#### Scenario: Not enough space for the import

- **GIVEN** a device without a completed import and without enough free space for one
- **WHEN** the app launches
- **THEN** the switch is aborted, the SwiftData data is unchanged, and the blocking screen names the missing space and offers a retry

#### Scenario: A damaged shared database before the switch

- **GIVEN** a completed import and a shared database that opens but fails its quick integrity check on a device that has not switched
- **WHEN** the app launches
- **THEN** the damaged database is moved aside and kept, a new one is imported and switched to, and SwiftData is unchanged

#### Scenario: A damaged shared database after the retained copies reached their limit

- **GIVEN** three moved-aside directories, SwiftData with orders, and an imported shared database that fails its quick integrity check on a device that has not switched
- **WHEN** the app launches and the user retries
- **THEN** the launch shows the blocking screen that states that too many copies are kept, and the retry moves the damaged database aside, imports again and records the shared database as the primary store, with four moved-aside directories kept

#### Scenario: Retrying with unchanged data

- **GIVEN** an aborted switch whose recorded source checksum equals the current SwiftData checksum
- **WHEN** the app launches again
- **THEN** the stores are compared again and the shared database is not rebuilt

#### Scenario: The user retries with unchanged data

- **GIVEN** the blocking screen of the same aborted switch
- **WHEN** the user retries
- **THEN** the shared database is rebuilt once, and the switch runs when both stores are equal afterwards

#### Scenario: Interrupted between the two records

- **GIVEN** the migration state records the switch, the shared database has an import completion marker, and the migration metadata has no switch time or the time of an earlier switch
- **WHEN** the app launches
- **THEN** the shared database is the primary store, the recorded switch time is written to the migration metadata, and the legacy store is recorded as retired

#### Scenario: Repeated interruptions stop the retries

- **GIVEN** five consecutive launches were terminated during the import of the switch procedure
- **WHEN** the app launches again
- **THEN** the blocking screen appears, no import starts, and the SwiftData data is unchanged

#### Scenario: The device clock moved backwards before the switch

- **GIVEN** both the migration state and the migration metadata record a landing time that is later than the current device time
- **WHEN** the switch is recorded and the migration state file is lost afterwards
- **THEN** the recorded switch time is later than the landing time, and the shared database is still inferred as the primary store

#### Scenario: The switch record cannot be confirmed

- **GIVEN** writing the migration state fails and its previous content cannot be restored
- **WHEN** the switch procedure ends
- **THEN** the blocking screen for an unavailable state file is shown, and a retry continues from the content of the file

#### Scenario: Interrupted after the currency metadata was copied

- **GIVEN** the app was terminated after the cached currency metadata was copied and before the migration state was written
- **WHEN** the app launches again without a network connection
- **THEN** the switch procedure runs again, the switch is recorded, and the currency list is the same as before the switch

#### Scenario: An empty legacy store on a landed device

- **GIVEN** a device that landed on 2.7.0, whose SwiftData store has no order while the shared database has 12 orders and an import completion marker
- **WHEN** the app launches and the user chooses to use the shared database
- **THEN** the order list shows the 12 orders, the legacy store is recorded as retired, and no SwiftData record is written

#### Scenario: Continuing without restoring keeps the shared database

- **GIVEN** a SwiftData store without orders, and a shared database with 12 orders
- **WHEN** the user chooses to continue without restoring and confirms
- **THEN** the shared database with the 12 orders and its photos is moved aside and kept, and the app continues with a new shared database without orders

#### Scenario: An empty legacy store and a damaged shared database

- **GIVEN** a SwiftData store without orders that is waiting for import, and a shared database with 12 orders that fails the quick integrity check
- **WHEN** the app launches and the user confirms moving the shared database aside
- **THEN** the blocking screen shows 12 orders without offering to use them and nothing is moved before the confirmation, and afterwards the damaged database is kept in a moved-aside directory and the switch completes with an empty ledger

#### Scenario: No legacy store while the shared database has orders

- **GIVEN** no SwiftData store file, a migration state that does not record the shared database as the primary store, and a shared database with 12 orders and a completed import
- **WHEN** the app launches and the user either uses the shared database or confirms moving it aside
- **THEN** the blocking screen shows 12 orders and nothing changes before the choice, using the shared database shows the 12 orders, and moving it aside keeps it in a moved-aside directory and starts with an empty ledger

### Requirement: A shared database that cannot be opened blocks the normal interface

This requirement applies after an inferred primary store has been inferred again under "The primary store is decided by the migration state". While the migration state records the shared database as the primary store, when the shared database does not exist, cannot be opened, fails its quick integrity check, or records neither a completed import, nor the absence of legacy data, nor an empty start, or when its launch was interrupted three times in a row, the app SHALL NOT create a database in its place and SHALL show the persistence failure screen with a message that states why the ledger cannot be used, without naming a database, and that moving it aside keeps its files, SHALL record a fault-level diagnostic, SHALL NOT fall back to showing SwiftData data, SHALL NOT open SwiftData, and SHALL NOT import automatically. The existence of the file SHALL be decided before a database driver is created. A retry SHALL open the shared database once more. Moving the shared database aside SHALL require explicit confirmation and SHALL use the single reset entry point and move rather than delete the files, including the order photos. After the confirmation, the app SHALL first record in one atomic write of the migration state that the shared database is no longer the primary store, together with the target of the move, and SHALL move the directory only afterwards, so that an interruption between the two steps never leaves an empty database recorded as the primary store; it SHALL NOT record a rollback landing and SHALL keep the recorded retirement. When the reason is three interrupted launches in a row, the app SHALL rename the directory without opening the old database, SHALL write the retirement records of the migration state into the new database, and SHALL record there that the other migration records were not carried over. An interrupted move SHALL be finished at the next launch before the launch path is decided, except as defined by `legacy-store-import` for a move that renames the files without opening them. The app SHALL then decide the launch path again: a device with a retired legacy store continues as stated in "A retired legacy store is imported again only at the user's request", a device whose legacy store is waiting for import runs the switch procedure, and a device without a legacy store starts with an empty ledger and does not show the recovery screen. The confirmation SHALL state whether the user then chooses how to start, the legacy store is imported, or an empty ledger follows. Moved-aside directories SHALL be found by their directory name rather than from a list in the migration state.

#### Scenario: A truncated database file

- **GIVEN** the shared database file is truncated after the switch
- **WHEN** the app launches
- **THEN** the persistence failure screen is shown and no order list appears

#### Scenario: Moving aside after confirmation

- **GIVEN** the persistence failure screen for a truncated shared database on a retired device
- **WHEN** the user confirms moving the shared database aside
- **THEN** the shared database directory and its photos are renamed and kept, no import runs, and the recovery screen offers to start with an empty ledger or to import the legacy store again

#### Scenario: Interrupted before the directory is moved

- **GIVEN** the user confirmed moving the shared database aside on a retired device, and the app was terminated after the migration state was written and before the directory was moved
- **WHEN** the app launches again
- **THEN** the old directory is moved aside before a new database is created, the recovery screen is shown afterwards, and SwiftData is neither opened nor changed

#### Scenario: Moving aside after repeated interruptions

- **GIVEN** a retired device whose last three launches were terminated while the shared database was opened
- **WHEN** the user confirms moving the shared database aside
- **THEN** the old directory is kept under another name without being opened, the new database records the same retirement time and data date as the migration state, its issue list states that the migration records were lost, and the recovery screen is shown

#### Scenario: The shared database file is missing

- **GIVEN** the migration state records the shared database as the primary store and its file does not exist
- **WHEN** the app launches
- **THEN** the persistence failure screen is shown and no database file is created

#### Scenario: An empty database recorded as primary

- **GIVEN** a migration state that records the shared database as the primary store and a shared database without any of the three completion records
- **WHEN** the app launches
- **THEN** the persistence failure screen is shown, no order list appears, and no missing record is filled in

#### Scenario: Moving aside on an App Store installation

- **GIVEN** a device that never held a SwiftData store and whose shared database cannot be opened
- **WHEN** the user confirms moving the shared database aside
- **THEN** the app starts with an empty ledger without showing the recovery screen, and the moved-aside directory with its photos is kept

## REMOVED Requirements

### Requirement: Writes are written back to SwiftData after the switch

**Reason**: The write-back existed only so that a TestFlight device could return to a 2.x build with current data. The Phase 6 entry gate removes that need, and 3.0.0 writes only the shared database.

**Migration**: Writes stay on the shared database only, as stated in "Every ledger write passes through one ledger writer". During TestFlight a device that needs an earlier state installs the previous 3.0.0 build or restores the user's Finder backup; the cold backups are older snapshots kept for investigation.

### Requirement: A mismatch after the switch aligns SwiftData to the shared database

**Reason**: Without the write-back the two stores diverge by design, so comparing and aligning them has no meaning.

**Migration**: None; the daily comparison and the alignment are removed together with the write-back.

### Requirement: The previous build can always read the data

**Reason**: The guarantee depended on the write-back keeping SwiftData current; once it stops, a previous build no longer sees data written by 3.0.0, and the shared database schema is free to change through verified migrations.

**Migration**: Rolling back after the App Store release restores the user's Finder backup; schema changes of the shared database follow `shared-ledger-database`.

### Requirement: SwiftData that cannot be opened after the switch does not block the interface

**Reason**: From 3.0.0 on the app does not open SwiftData after the switch, so a SwiftData store that cannot be opened has no effect on launch.

**Migration**: When SwiftData is opened at all, it is for an import, as stated in "SwiftData is opened only for a pending legacy import"; a failure there follows the precondition checks of `legacy-store-import`.
