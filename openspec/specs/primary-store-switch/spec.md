# primary-store-switch Specification

## Purpose

定義共用帳本資料庫成為 iOS 主要資料來源的規則：何時切換、沒有切換時擋住介面、帳本寫入的唯一入口與順序、切換後如何寫回 SwiftData 與處理不符、任一邊打不開時的處置，以及讓前一版可以回退的限制。不涵蓋影子期的比對、重建與回退落地程序 (見 `shadow-dual-write`)，也不涵蓋停止寫回的條件 (見 `kmp-migration-governance`)。

## Requirements

### Requirement: The primary store is fixed by a build constant

The primary ledger store SHALL be chosen by a constant compiled into the build together with the migration state, and the app SHALL NOT offer a user setting or remote configuration that changes it. In a build whose constant selects the shared database, the shared database SHALL be the primary store only while the migration state records it as the primary store and the shared database has an import completion marker; when the migration state records SwiftData or nothing, including after a rollback landing, the app SHALL first finish an unfinished move of the shared database and then run the switch procedure. A build whose constant selects SwiftData SHALL run the landing procedure of the shadow period when the migration state records the shared database as the primary store. When the primary store was inferred as the shared database because its migration metadata could not be read, the app SHALL infer it again at the first launch or retry that can read the metadata, before any import, switch, landing or alignment starts, and SHALL show the blocking screen when the new state cannot be written. In a build whose constant selects the shared database, every ledger screen and the currency metadata service SHALL read and write only the shared database. The primary store SHALL be decided before the normal interface appears and SHALL NOT change while the app runs.

#### Scenario: Looking for a switch in the interface

- **WHEN** the settings screen and the migration status screen are inspected
- **THEN** neither offers a control that changes the primary store

#### Scenario: The recorded primary store was never filled

- **GIVEN** the migration state records the shared database as primary and the shared database has no import completion marker
- **WHEN** a build whose constant selects the shared database launches
- **THEN** the shared database is treated as unavailable, no switch time is written, and no SwiftData record is changed

#### Scenario: Upgrading again after a rollback

- **GIVEN** a device that switched, was rolled back to 2.7.0, landed, and recorded order `B0001` in SwiftData whose shared write was lost
- **WHEN** a build whose constant selects the shared database launches
- **THEN** the switch procedure runs again, and order `B0001` appears in the order list afterwards

#### Scenario: An inferred primary store is confirmed later

- **GIVEN** a device that never switched, whose migration state file was lost and was inferred while the shared database could not be read
- **WHEN** the app launches after the migration metadata can be read again
- **THEN** SwiftData is recorded as the primary store before any other step runs, and every order that SwiftData holds is still there

#### Scenario: Reading after the switch

- **GIVEN** the migration state records the shared database as the primary store
- **WHEN** the order list is read
- **THEN** the orders are read from the shared database and not from SwiftData

#### Scenario: Refreshing currency metadata after the switch

- **GIVEN** the migration state records the shared database as the primary store
- **WHEN** the currency metadata is refreshed
- **THEN** only the shared database is written, and SwiftData receives no write

---
### Requirement: The switch happens only when both stores match

Before it starts the switch procedure, the app SHALL run the quick integrity check on an existing shared database; a damaged one SHALL be moved aside and kept so that a new import can fill a new database. When the limit of kept copies does not allow that, or the orders of SwiftData cannot be counted while the shared database is damaged and has orders, the app SHALL NOT start the switch procedure and SHALL show the blocking screen defined by "A build from 3.0.0 on never shows the ledger from SwiftData"; for the limit, that screen SHALL state that too many copies are kept, and a retry by the user SHALL move the damaged database aside and switch in the same launch. Before the root screen loads any data, while the preparing screen is shown, the app SHALL complete the import if it has not completed and compare both stores by the dataset checksum, the per-record hashes, the control totals and the read results. When the import cannot start or fails, the app SHALL abort the switch. After every aborted switch the app SHALL show the same blocking screen with the reason. An aborted switch SHALL record a `primarySwitchAborted` issue when the shared database is open; when it is not open, the reason SHALL be shown on the blocking screen and the status screen and sent in the diagnostic summary only. When both stores are equal, the app SHALL copy the cached currency metadata into the shared database unless the shared copy is newer, then write the migration state in one atomic write with the shared database as the primary store, as holding data that has not been landed, and with the switch time, then record the same switch time and the checksum in the migration metadata, and use the shared database as the primary store. The switch time SHALL be later than every landing time recorded in the migration state and in the migration metadata, also when the device clock moved backwards. When the migration state can be neither written nor restored to its previous content, the app SHALL show the blocking screen of the shadow period for an unavailable state file, and a retry SHALL continue from the content that the file actually has.

When the app launches with a recorded switch whose time is missing from the migration metadata or later than the one there, it SHALL write the recorded time to the migration metadata, provided that the import completion marker is present. When it records a switch and on every launch with a recorded switch, the app SHALL remove the attempt count, the backup name and the stop reason of an unfinished landing. When any of them was present at a launch with a recorded switch, the app SHALL align SwiftData.

When the stores differ, the app SHALL record the differences, clear the shared database in place and import it again from SwiftData, and compare again; when they still differ, the app SHALL keep SwiftData recorded as the primary store, record a `primarySwitchAborted` issue, record the source checksum of the attempt, and show the needs attention state on the status screen. When the datasets are equal and only the read results or the control totals differ, the app SHALL abort the switch without rebuilding. While the switch is aborted, the ledger SHALL NOT be written outside the switch procedure. After an aborted or interrupted switch, the app SHALL retry once on each cold launch and SHALL rebuild only when the SwiftData checksum differs from the recorded source checksum; a retry that the user requests SHALL rebuild once although the checksum is unchanged. The automatic retry SHALL stop after three consecutive import failures or five consecutive interruptions until the user retries. When SwiftData has no order while the shared database has orders, the app SHALL NOT start the procedure before the user has chosen on the blocking screen defined by `shadow-dual-write`; choosing to restore SHALL copy the cached currency metadata as the switch does, SHALL continue when that copy fails, and SHALL record the switch and align SwiftData to the shared database. The preparing screen SHALL state from its start that the app has to stay open and SHALL NOT offer to skip.

#### Scenario: A clean switch

- **GIVEN** both stores are equal
- **WHEN** the app launches for the first time with the shared database selected
- **THEN** the switch is recorded in the migration state and the migration metadata, and an order that exists only in the shared database afterwards is visible in the order list

#### Scenario: The stores cannot be reconciled

- **GIVEN** the stores still differ after rebuilding the shared database
- **WHEN** the switch procedure ends
- **THEN** SwiftData stays recorded as the primary store, a `primarySwitchAborted` issue is recorded, and the blocking screen appears without any order list

#### Scenario: Not enough space for the import

- **GIVEN** a device without a completed import and without enough free space for one
- **WHEN** a build whose constant selects the shared database launches
- **THEN** the switch is aborted, the SwiftData data is unchanged, the blocking screen states that the device lacks free space without any order list, and the status screen opened from it shows needs attention

#### Scenario: A damaged shared database before the switch

- **GIVEN** a completed import and a shared database that opens but fails its quick integrity check
- **WHEN** a build whose constant selects the shared database launches
- **THEN** the damaged database is moved aside and kept, a new one is imported and switched to, and SwiftData is unchanged

#### Scenario: A damaged shared database after the retained copies reached their limit

- **GIVEN** three moved-aside directories, SwiftData with orders, and an imported shared database that fails its quick integrity check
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
- **THEN** the shared database is the primary store and the recorded switch time is written to the migration metadata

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

---
### Requirement: Writes are written back to SwiftData after the switch

After the switch, every ledger write SHALL be performed on the shared database first and, when it changed the shared database, SHALL be repeated on SwiftData in the order in which the writes were committed, whichever path requested them. Saving an order, updating its status and updating its receipt status SHALL write back the whole order as it was committed; every other write SHALL be repeated with the same arguments. The write-back SHALL store the committed content without checking what the caller had seen, because the shared database has already accepted it. A failed write-back SHALL NOT fail the user's operation. A write SHALL return after the shared database has committed it and SHALL NOT wait for its write-back, also when an earlier write-back has not returned.

After each write-back the app SHALL persist the sequence of that write as the applied sequence, together with the sequence of the last different result that no comparison has resolved. When a write was not written back, or its outcome is unknown, the persisted applied sequence SHALL NOT advance until a comparison or an alignment has covered that write, also when later writes are written back. The stores SHALL count as possibly different when the write intent sequence and the applied sequence differ, when a different result is unresolved, or when the sequence file is missing; when they do at launch, the app SHALL align SwiftData immediately.

Photo bytes carried by a write SHALL be passed to the shared database as staging file paths. Every write that carries photos SHALL write back the photos, and writes that do not carry photos SHALL leave the photos stored in SwiftData unchanged. The write-back SHALL read the bytes from the photo files of the shared database and SHALL verify them against the recorded hashes before it changes SwiftData. When a file is missing, cannot be read or does not match its hash, the app SHALL NOT write back any part of that write, SHALL treat its outcome as unknown, and SHALL request a comparison that also checks the content of the photo files. When the shared database committed a write and its result cannot be read, the app SHALL report the operation as failed, SHALL still write it back, SHALL mark the stores as unconfirmed and SHALL request a comparison.

#### Scenario: Creating an order with photos after the switch

- **WHEN** the user creates an order with two photos after the switch
- **THEN** the SwiftData store contains the order with the same two photos, and both stores are equal

#### Scenario: Changing the status of an order with photos

- **WHEN** the status of an order with photos is changed after the switch
- **THEN** the photos stored in SwiftData for that order are unchanged

#### Scenario: Replacing the photo of an order

- **WHEN** an order with one photo is saved with another photo after the switch
- **THEN** the SwiftData store contains the order with only the new photo

#### Scenario: A write-back does not return

- **GIVEN** a write-back of an earlier write that has not returned
- **WHEN** the user saves another order
- **THEN** the save returns, and its write-back waits for the earlier one

#### Scenario: The app is terminated before a write-back

- **GIVEN** an order was saved to the shared database and the app was terminated before the write-back
- **WHEN** the app launches again
- **THEN** SwiftData is aligned before the next daily comparison and contains the order

#### Scenario: The app is terminated after SwiftData was written

- **GIVEN** the app was terminated after a write-back stored an order in SwiftData and before the applied sequence was persisted
- **WHEN** the app launches again
- **THEN** the stores count as possibly different, one alignment runs, and both stores are equal

#### Scenario: A write-back that is lost before a successful one

- **GIVEN** the outcome of one write-back is unknown
- **WHEN** a later write is written back and the app is terminated before the requested comparison finished
- **THEN** the next launch still counts the stores as possibly different and aligns SwiftData

#### Scenario: The photo file is gone before the write-back

- **GIVEN** an order that was created with one photo and removed again before its creation was written back, so that its photo file no longer exists
- **WHEN** the write-back of the creation runs
- **THEN** it writes nothing to SwiftData, its outcome is unknown, and the comparison that follows leaves both stores equal without the order

#### Scenario: The photo file is damaged before the write-back

- **GIVEN** an order whose photo is stored in both stores, and a photo file of the shared database that is damaged without changing its size
- **WHEN** a write that carries that photo is written back
- **THEN** the photo stored in SwiftData is unchanged, and the comparison that follows restores the file from SwiftData

#### Scenario: The result of a committed write cannot be read

- **GIVEN** a write that the shared database committed and whose result cannot be converted
- **WHEN** the write returns
- **THEN** the caller receives a failure, SwiftData receives the write, the stores count as possibly different until a comparison has covered the write, and a comparison is requested

---
### Requirement: A mismatch after the switch aligns SwiftData to the shared database

After the switch, a mismatch found by a comparison, by a write-back result or by unequal persisted sequences SHALL pause the write-back, restore missing or damaged photo files of the shared database from SwiftData where the recorded hashes match, compare again, and only when the data still differs write a cold backup of the SwiftData store without replacing the original backup and align SwiftData to the shared database with the alignment of the shadow period: insert and update differing records, remove records that the shared database does not contain after recording their identifiers, rewrite photos only where their hashes differ, and process the orders in bounded batches. When the shared database cannot be read, the app SHALL stop the write-back and SHALL NOT align. The alignment SHALL refuse to start when the shared database has no order while SwiftData has orders. The write-back SHALL resume only when a following comparison matches; otherwise the app SHALL record the failure, keep the write-back stopped and show the needs attention state. When a photo file can be restored from neither store, the app SHALL compare the per-record hashes of the other records, SHALL keep the write-back active when they match, and SHALL show the needs attention state with the identifier of the affected order. Reading the photos of an order SHALL verify the content of every file against its recorded hash and SHALL report the read as failed when they differ, so that a later save cannot replace the good copy in SwiftData. A read that fails because a photo file is missing, unreadable, or differs in size or content SHALL also request a comparison in the background, unless the order is already listed as having a photo that neither store can provide; a read that was cancelled or that failed in the database SHALL NOT request one. The comparison at launch and the daily comparison SHALL check photo files by existence and size; a comparison that the user or a failed photo read requests, one that follows a failed write-back, and the check after an alignment SHALL also check their content. When a check by size finds a photo difference, the app SHALL check the content before it decides whether the data differs, so that a damaged photo that neither store can provide does not cause a cold backup on every comparison. A mismatch after the switch SHALL NOT clear, move aside or rebuild the shared database.

#### Scenario: A missed write-back

- **GIVEN** one write-back failed after the switch
- **WHEN** the daily comparison runs
- **THEN** a cold backup under `MigrationBackups/alignment-<UTC time>/` exists, the original backup is unchanged, SwiftData is aligned, both stores are equal and the write-back resumes

#### Scenario: A missing photo file in the shared database

- **GIVEN** a photo file of the shared database was deleted outside the app and SwiftData holds the same photo
- **WHEN** the daily comparison runs
- **THEN** the file is restored from SwiftData, an issue records it with the order identifier, both stores are equal, and the write-back stays active

#### Scenario: A photo file whose content changed without changing its size

- **GIVEN** a photo file of the shared database whose content was damaged while its size stayed the same, and SwiftData holds the same photo
- **WHEN** the user requests a comparison
- **THEN** the comparison restores the file from SwiftData, and both stores are equal

#### Scenario: Opening an order whose photo file is damaged

- **GIVEN** a photo file of the shared database that is missing, truncated, or damaged without changing its size, and SwiftData holds the same photo
- **WHEN** the photos of the order are read, and read again after the background comparison finished
- **THEN** the first read reports a failure instead of the damaged photo, and the second read returns the photo restored from SwiftData

#### Scenario: A damaged photo that SwiftData does not hold

- **GIVEN** a photo file of the shared database whose content is damaged, and a SwiftData store that does not hold that photo
- **WHEN** the daily comparison runs on two consecutive days
- **THEN** no cold backup is written on either day, the write-back stays active, and the status screen names the order

#### Scenario: A photo missing from both stores

- **GIVEN** a photo file of order `A0005` that neither store can provide
- **WHEN** the daily comparison runs and every other record matches
- **THEN** the write-back stays active, no cold backup is written, and the status screen names `A0005`

#### Scenario: The shared database has no order

- **GIVEN** the shared database has no order and SwiftData has 300 orders after the switch
- **WHEN** an alignment is requested
- **THEN** the alignment is refused, the write-back stops, and SwiftData still has 300 orders

#### Scenario: The alignment is interrupted

- **GIVEN** the app was terminated after half of the differing orders were written to SwiftData
- **WHEN** the app launches again
- **THEN** the alignment runs again, both stores are equal when it finishes, and the shared database is unchanged

#### Scenario: A landing of the previous build was interrupted

- **GIVEN** 2.7.0 was installed after the switch and was terminated after its landing rewrote half of the differing orders, and the two persisted sequences are equal
- **WHEN** a build whose constant selects the shared database launches
- **THEN** SwiftData is aligned at that launch, both stores are equal, and the records of the unfinished landing are removed

#### Scenario: A storage failure on SwiftData after the switch

- **GIVEN** the SwiftData save fails during a write-back because the disk is full
- **WHEN** the comparison that follows finds a mismatch
- **THEN** the shared database keeps all its ledger rows and only SwiftData is aligned

---
### Requirement: The previous build can always read the data

From the release that starts the shadow period until the write-back stops, the shared database schema SHALL NOT change, and values persisted in either store SHALL use only the enumeration cases and value formats that the 2.7.0 build can decode, so that the previous build can open and land a shared database written by the current one. During the same period the migration state file and the sequence file SHALL stay readable by 2.7.0: their schema version SHALL stay 1, new fields SHALL be optional, and existing fields SHALL keep their meaning. Installing the previous build SHALL show the data written by the current build, because its landing procedure aligns SwiftData to the shared database. The upload date and the expiry date of the 2.7.0 build SHALL be recorded, and the build SHALL be renewed before it expires. After the switch, 2.7.0 SHALL be the only rollback target from before the switch: when the first build whose constant selects the shared database is uploaded, every build older than 2.7.0 SHALL be expired in App Store Connect before that build is installed. Before a build is uploaded during this period, the rollback and the upgrade SHALL be rehearsed on a simulator with an app built from the 2.7.0 tag, installed over the candidate build and replaced by it again.

#### Scenario: Rolling back after writing data

- **GIVEN** orders were created and edited after the switch and one write-back was lost
- **WHEN** the files are opened with the 2.7.0 composition and its landing completes
- **THEN** the orders read from SwiftData equal those in the shared database, and the shared database opens without a migration

#### Scenario: Rehearsing with the frozen build

- **GIVEN** an app built from the 2.7.0 tag with orders, photos and reference data, over which the candidate build was installed and used, with its last write followed by a forced termination
- **WHEN** the app from the 2.7.0 tag is installed over the candidate build, used, and replaced by the candidate build again
- **THEN** after each installation the orders, photos and reference data equal those written last, and no write of either build is missing

#### Scenario: An older build after the switch

- **WHEN** the first build whose constant selects the shared database is available in TestFlight
- **THEN** no build older than 2.7.0 can be installed from TestFlight, and the iOS README states that 2.7.0 is the oldest build that can be installed as a rollback, and that 2.8.0 is to be tried first when 3.0.0 has a problem

#### Scenario: A new persisted enumeration case is proposed

- **WHEN** a change during Phase 4 proposes a new order status case
- **THEN** the case is deferred until the write-back has stopped

---
### Requirement: A shared database that cannot be opened blocks the normal interface

This requirement applies after an inferred primary store has been inferred again under "The primary store is fixed by a build constant". While the migration state records the shared database as the primary store, when the shared database does not exist, cannot be opened, fails its quick integrity check or has no import completion marker, when its launch was interrupted three times in a row, or when it has no order while SwiftData opens and has orders, the app SHALL show the blocking screen of the shadow period with a message that states why the latest data cannot be used, without naming a database, and that the original files stay on the device, SHALL record a fault-level diagnostic, SHALL NOT fall back to showing SwiftData data, SHALL NOT import automatically, and SHALL NOT change SwiftData. The existence of the file SHALL be decided before a database driver is created. Moving the shared database aside SHALL require explicit confirmation after the screen states the number of SwiftData orders and that writes made after the last successful write-back are not in SwiftData. After the confirmation the app SHALL write a cold backup, then record SwiftData as the primary store together with the landing time and the target of the move in one atomic write of the migration state, then move the files through the single reset entry point without deleting them, and then run the switch procedure; an interruption between any two of these steps SHALL be continued at the next launch, except as defined by `legacy-store-import` for a move that renames the files without opening them. When the reason is three interrupted launches in a row, the app SHALL NOT open the shared database again: in the same launch it SHALL rename the files without opening them, SHALL record in the new database that the migration records of the old one were not carried over, and SHALL then run the switch procedure. When SwiftData cannot be opened either, the blocking screen SHALL offer the existing recovery of the SwiftData store instead of the rebuild; when the migration state file is the reason, it SHALL offer only a retry, because neither store is known to be the latest.

#### Scenario: A truncated database file

- **GIVEN** the shared database file is truncated after the switch
- **WHEN** the app launches
- **THEN** the blocking screen states that the file that holds the latest data cannot be used, and no order list appears

#### Scenario: Rebuilding from SwiftData after confirmation

- **GIVEN** the blocking screen for a truncated shared database
- **WHEN** the user confirms moving the shared database aside
- **THEN** the shared database directory is renamed and kept, the import and the switch procedure run, and the normal interface shows the SwiftData data

#### Scenario: The recovery is interrupted

- **GIVEN** the user confirmed moving the shared database aside and the app was terminated after the migration state was written, after the directory was renamed, or after the new database was created
- **WHEN** the app launches again
- **THEN** the move and the switch procedure finish, the SwiftData records are the same as before the confirmation, and the normal interface shows them

#### Scenario: Continuing after repeated interruptions

- **GIVEN** three launches in a row were interrupted while the shared database was the primary store
- **WHEN** the user confirms continuing with the SwiftData data
- **THEN** in the same launch the old directory is kept under another name without being opened, the import and the switch run, the normal interface shows the SwiftData data, and the issue list states that the migration records were lost

#### Scenario: The shared database file is missing

- **GIVEN** the migration state records the shared database as primary and its file does not exist
- **WHEN** the app launches
- **THEN** the blocking screen is shown and no database file is created

#### Scenario: Neither store can be opened

- **GIVEN** the migration state records the shared database as primary, and neither the shared database nor the SwiftData store can be opened
- **WHEN** the app launches
- **THEN** the blocking screen offers the recovery of the SwiftData store, and both original stores are kept after the recovery and the rebuild finish

---
### Requirement: SwiftData that cannot be opened after the switch does not block the interface

While the migration state records the shared database as the primary store, when the SwiftData store cannot be opened, the app SHALL render the normal interface from the shared database, SHALL disable the write-back, the daily comparison and the alignment, SHALL NOT write to the in-memory fallback container, SHALL record a fault-level diagnostic, and SHALL show on the migration status screen that a rollback to the previous build is unavailable. When SwiftData opens again on a later launch, the app SHALL align it before resuming the write-back.

#### Scenario: SwiftData fails to open after the switch

- **GIVEN** the switch is recorded and the SwiftData store fails to open
- **WHEN** the app launches and the user saves an order
- **THEN** the normal interface is shown, the order is saved to the shared database, the in-memory container receives no write, and the status screen shows that the rollback is unavailable

---
### Requirement: Every ledger write passes through one ledger writer

Every write that changes orders, campaigns, campaign reminder links or reference data SHALL pass through one ledger writer, whichever shared store or entry point of the shared module requests it, and also while the write-back is paused, stopped or unavailable. The ledger writer SHALL perform one write at a time, in the order in which the writes arrive, and the data module SHALL offer other modules no way to perform such a write without it. Bulk import, clearing, migration records and the cached currency metadata SHALL keep their own entry points and SHALL NOT be written back.

On a platform with a legacy store, the write-back SHALL be attached to the ledger writer once, before the first ledger write. A write that is attempted earlier SHALL fail and SHALL leave the shared database unchanged, and attaching a second write-back SHALL be refused. Before each write the app SHALL persist an increased write intent sequence, also when the write-back is stopped or SwiftData cannot be opened. After the write the ledger writer SHALL report whether the shared database changed; a write that changed it SHALL be queued for the write-back before the next write starts and before any reader is told that the data changed. A write that changed nothing, because its transaction failed, its identifier already exists or the stored order differs from the one the caller saw, SHALL NOT be repeated on SwiftData and SHALL NOT make the stores count as possibly different. A write that is refused before its transaction starts SHALL NOT take a sequence. Every write operation SHALL be registered with the operation that writes it back, and an unregistered one SHALL fail a test of the shared build. A platform without a legacy store SHALL queue no write-back and SHALL persist no sequence.

Cancelling the caller SHALL NOT stop a requested write, and the caller SHALL receive the actual result. An unexpected failure of one write SHALL be reported to its caller and SHALL NOT keep later writes from running. While the shared database is closed, a write SHALL fail with the unavailable failure without waiting.

The ledger writer SHALL provide an exclusive section that starts after the running write has finished and during which new writes wait. The section SHALL end when its work returns or fails, also when its caller was cancelled, and the result of the work SHALL always be delivered. After the normal interface has appeared, only the shared database of the two stores SHALL be read inside a section, for the row snapshot and the read results of a comparison; the photo files SHALL be checked, and SwiftData SHALL be read, backed up and aligned, outside the section while the write-back is paused, so that a write of the user commits during that time and is written back after the write-back resumes. A photo that a write replaced or removed after the snapshot SHALL NOT count as damaged. Before the normal interface appears, the import and the switch MAY read SwiftData inside a section while it is the primary store. A ledger write or a wait for pending writes that is requested from inside a section SHALL stop the app with the reason instead of waiting forever. Work that a section only starts SHALL NOT count as being inside it.

When the app moves to the background while writes, write-backs, a comparison or an alignment are pending, it SHALL request background execution time to finish them, including the writes that a closed shared store has started.

#### Scenario: Two concurrent writes from different paths

- **WHEN** two callers of the shared module each start a write at the same time
- **THEN** both are committed one after the other, and SwiftData receives them in the order in which they were committed

#### Scenario: Interleaved writes from both paths

- **GIVEN** the operations of a recorded repository scenario
- **WHEN** two callers of the shared module send them alternately
- **THEN** the dataset checksums of the shared database and SwiftData are equal at the end

#### Scenario: The caller is cancelled

- **GIVEN** a save of order `A0001` that waits for another write to finish
- **WHEN** the caller of the save is cancelled
- **THEN** `A0001` is committed and written back once, and the caller receives the success of the save

#### Scenario: A write that changes nothing

- **GIVEN** an order `A0001` in both stores and equal persisted sequences
- **WHEN** another order with the identifier `A0001` is created
- **THEN** the caller receives the identifier collision, SwiftData receives no write, and the persisted sequences are equal again

#### Scenario: A write before the write-back is attached

- **GIVEN** an iOS environment whose write-back has not been attached
- **WHEN** an order is created
- **THEN** the write fails, the shared database has no order, and no sequence is persisted

#### Scenario: One write ends with an unexpected exception

- **GIVEN** a write whose transaction raises an unexpected exception, or a cancellation exception although nothing was cancelled
- **WHEN** another write follows
- **THEN** the first caller receives a save failure, and the second write is committed and written back

#### Scenario: Writes during a comparison

- **WHEN** 20 writes are sent at 50 millisecond intervals while a comparison runs
- **THEN** the comparison reports both stores equal and records no mismatch

#### Scenario: A write during an alignment

- **GIVEN** an alignment that has read the shared database and is writing to SwiftData
- **WHEN** the user saves an order
- **THEN** the save returns before the alignment finishes, its write-back runs after the write-back has resumed, and both stores are equal afterwards

#### Scenario: An order is deleted while the photo files are checked

- **GIVEN** a snapshot of the orders `A1` and `A2` with one photo each, and a check that has read the photo of `A1`
- **WHEN** the user deletes `A2`
- **THEN** the deletion returns before the check ends, and the photo of `A2` does not count as damaged

#### Scenario: The caller of an exclusive section is cancelled

- **GIVEN** a snapshot that waits for the running write and a caller that is cancelled meanwhile
- **WHEN** the running write finishes
- **THEN** the snapshot is taken and delivered, and the next write is committed

#### Scenario: Work that a section started requests a comparison

- **GIVEN** a write-back that waited during a comparison and fails after the section has let the write-back resume
- **WHEN** that write-back requests another comparison while no other work of the migration engine runs
- **THEN** the other comparison runs and finishes, and the app is not stopped

#### Scenario: Writing while the shared database is closed

- **GIVEN** a closed shared database
- **WHEN** an order is saved
- **THEN** the save fails with the unavailable failure without waiting, and SwiftData is unchanged

#### Scenario: A new write operation without a write-back

- **GIVEN** a campaign write operation that was added without the operation that writes it back
- **WHEN** the tests of the shared build run
- **THEN** a test fails and names the new operation

#### Scenario: Writing on Android

- **GIVEN** a platform without a legacy store
- **WHEN** an order is created
- **THEN** the order is stored, no write-back is queued, and no sequence is persisted

---
### Requirement: A build from 3.0.0 on never shows the ledger from SwiftData

A build whose constant selects the shared database SHALL show ledger screens only while the shared database is the primary store. Wherever this capability, `shadow-dual-write` or `legacy-store-import` shows the normal interface with SwiftData as the primary store, such a build SHALL show a blocking screen instead. That screen SHALL state that the data migration has not finished, the reason, that the data is still on this device, and that the 2.8.0 build can be installed again to keep working; it SHALL offer a retry and an entry to the migration status screen, and SHALL NOT show any ledger screen. A migration state file that cannot be written SHALL keep its own blocking screen, which offers a retry and to continue with the data on this device, and SwiftData that is the primary store and cannot be opened SHALL keep its recovery screen with its recovery action. The rules of `shadow-dual-write` about ledger writes that start with SwiftData, including holding, repeating or skipping them on the shared database, SHALL apply only to a build whose constant selects SwiftData.

A retry SHALL decide again from the current state of the files and SHALL finish the move of the shared database, the import and the switch in the same launch when nothing prevents them. A retry that the user requests SHALL pass the limit of failed imports, the limit of unfinished imports and the limit of kept copies once; an automatic attempt SHALL NOT pass them. The count of interrupted launches SHALL be reset only after the action that the retry started has finished, and a retry that opens the shared database SHALL be counted before it does so. While the app is blocked, no import, comparison or rebuild SHALL run outside the launch preparation. The migration status screen that is opened from the blocking screen SHALL show the same reason and the record counts that can be read, SHALL change neither store by being opened, and SHALL require unlocking the app first when the app lock is enabled. A recheck on it SHALL be the same as a retry, and its compare action SHALL be disabled.

When SwiftData is the primary store and three launches in a row were interrupted while the shared database was opened, a retry SHALL keep the shared database under another name without opening it when SwiftData has orders. When SwiftData has no order or its orders cannot be counted, the retry SHALL open the shared database once instead, so that the user can choose as defined for an empty SwiftData store. When the shared database is the primary store or no migration state can be read, a retry SHALL open a shared database that was skipped because of interrupted launches once. When the user chooses on a blocking screen to continue with the data on this device, the app SHALL keep the shared database under another name, import and switch in the same launch. None of these actions SHALL delete or overwrite the ledger of either store.

#### Scenario: A retry succeeds

- **GIVEN** the blocking screen because of missing free space, and enough free space now
- **WHEN** the user retries, or requests a recheck on the migration status screen opened from it
- **THEN** the import and the switch run in the same launch, and the order list shows the orders of SwiftData

#### Scenario: The limit of failed imports is reached

- **GIVEN** a device whose import failed three times in a row
- **WHEN** the app launches and the user then retries
- **THEN** the launch shows the blocking screen without starting an import, and the retry starts one import

#### Scenario: Opening the shared database keeps terminating the app

- **GIVEN** SwiftData is the recorded primary store and has 300 orders, and three launches in a row were terminated while the shared database was opened
- **WHEN** the user retries on the blocking screen
- **THEN** the shared database is kept under another name without being opened, the 300 orders are imported, and the order list shows them

#### Scenario: Opening keeps terminating the app and SwiftData has no order

- **GIVEN** the same three terminations, SwiftData without orders, and a shared database with 12 orders that can be opened now
- **WHEN** the user retries
- **THEN** the shared database is opened once, nothing is moved, and the blocking screen for an empty SwiftData store shows 0 and 12 orders

#### Scenario: Retrying to open the primary store

- **GIVEN** three launches in a row that were terminated while the shared database was opened, a shared database that can be opened now, and a migration state that records it as the primary store or cannot be read
- **WHEN** the user retries on the blocking screen
- **THEN** the shared database is opened once, and the app continues as a launch without interruptions does

#### Scenario: SwiftData cannot be opened before the switch

- **GIVEN** SwiftData is the recorded primary store and cannot be opened
- **WHEN** a build whose constant selects the shared database launches
- **THEN** the recovery screen of the SwiftData store appears, its recovery action can be used, and no ledger screen appears

#### Scenario: Opening the status screen from the blocking screen

- **GIVEN** the blocking screen because of a switch that was aborted for differences
- **WHEN** the user opens the migration status screen
- **THEN** it shows the same reason and the record counts of both stores, the compare action is disabled, and neither store has changed

#### Scenario: A retry is terminated

- **GIVEN** the blocking screen after three interrupted launches
- **WHEN** the user retries, the app is terminated before the retry has finished, and the app launches again
- **THEN** the blocking screen appears again without opening the shared database

#### Scenario: The migration state file cannot be written

- **GIVEN** no migration state file, a device on which it cannot be written, and SwiftData as the only store with data
- **WHEN** the app launches
- **THEN** the blocking screen for an unavailable state file offers a retry and to continue with the data on this device, and no ledger screen appears

#### Scenario: The user continues with the data on this device

- **GIVEN** a blocking screen that offers to continue with the data on this device, and SwiftData with 300 orders
- **WHEN** the user confirms
- **THEN** in the same launch the shared database is kept under another name, the import and the switch run, and the order list shows the 300 orders
