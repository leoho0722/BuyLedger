# shadow-dual-write Specification

## Purpose

定義影子期的雙寫規則：SwiftData 仍是唯一的讀取來源時，每一次寫入如何在共用帳本資料庫重做、如何保持順序並偵測遺失、如何發現與修復不符、影子期統計的內容，以及曾以共用資料庫為主要來源的裝置回到 SwiftData 時的落地程序。不涵蓋第一次匯入 (見 `legacy-store-import`)，也不涵蓋共用資料庫成為主要來源後的切換與寫回 (見 `primary-store-switch`)。

## Requirements

### Requirement: Writes are repeated on the shared database through the shared repositories

While the migration state records SwiftData as the primary store, on a device whose import has completed, every write operation of the order, campaign and lookup services SHALL first be performed on the SwiftData store and, when it succeeds, SHALL be performed again with the same arguments through the corresponding shared repository. The services SHALL always be composed as mirrored services, and one write coordinator SHALL decide for each write whether and when its shared write runs. The snapshot of an import, rebuild or comparison SHALL be taken by the same consumer that serializes the writes, after every write that already started has finished, so that each write is either in the snapshot or held. Writes that succeed after an import or rebuild has taken its snapshot SHALL be held and applied in order after that import commits. Read operations SHALL use only the SwiftData store. A failure of the SwiftData write SHALL be returned to the caller without calling the shared repository. A failure or a different result on the shared repository SHALL NOT change the result returned to the caller, and a shared repository call that does not return SHALL NOT keep a write of the user from completing. The currency metadata service SHALL NOT be mirrored. Features SHALL keep using the services through their existing dependencies without code changes. While the migration state records the shared database as the primary store, reads and writes follow `primary-store-switch`.

#### Scenario: Saving an order during the shadow period

- **GIVEN** the import has completed
- **WHEN** the user saves an order
- **THEN** the save returns after the SwiftData write and the shared repository receives the same order afterwards

#### Scenario: The SwiftData write fails

- **GIVEN** the SwiftData save fails
- **WHEN** the user saves an order
- **THEN** the caller receives the storage failure and the shared repository is not called

#### Scenario: The shared repository fails

- **GIVEN** every shared repository call fails
- **WHEN** the user creates, edits and removes orders
- **THEN** every operation behaves for the user exactly as with SwiftData alone

#### Scenario: The shared repository does not return

- **GIVEN** a shared repository call that never returns
- **WHEN** the user saves two more orders
- **THEN** both saves return after their SwiftData writes

#### Scenario: Before the import completes

- **GIVEN** no import has taken its snapshot on the device
- **WHEN** the user saves an order
- **THEN** only the SwiftData store is written

#### Scenario: A write after the import snapshot

- **GIVEN** an import that has taken its snapshot and has not committed
- **WHEN** the user saves an order and the import then commits
- **THEN** the shared repository receives the saved order after the commit, and the next comparison finds both stores equal

#### Scenario: A write that is still running when the import starts

- **GIVEN** a write that received the permission to write only SwiftData and has not finished
- **WHEN** the import requests its snapshot
- **THEN** the snapshot is taken after the write finishes and contains it, and the next comparison finds both stores equal

#### Scenario: Refreshing currency metadata

- **GIVEN** the import has completed and the migration state records SwiftData as the primary store
- **WHEN** the currency metadata is refreshed
- **THEN** only the SwiftData store is written and no shared repository is called

#### Scenario: Reading after the switch

- **GIVEN** the migration state records the shared database as the primary store
- **WHEN** the order list is read
- **THEN** the orders are read from the shared database and not from SwiftData

---
### Requirement: Shared writes follow the order of the SwiftData writes

While the migration state records SwiftData as the primary store, the shared repository SHALL receive write operations in the order in which their SwiftData writes completed, also when writes are started concurrently. The ordering SHALL be kept by one consumer that serializes the write permission, the SwiftData write and the queuing of the shared write, so that two writes never interleave. Before every write, also when no shared write follows, the app SHALL persist an increased write intent sequence. After the shared write is handled, the app SHALL persist that sequence as the applied sequence, together with the sequence of the last different result that no comparison has resolved. While a write was not applied, or its outcome is unknown, the persisted applied sequence SHALL NOT advance until a comparison or an import has covered that write.

The stores SHALL be treated as possibly different when the two persisted sequences differ, when a different result is unresolved, or when the sequence file is missing. In that case the app SHALL take the comparison snapshot of SwiftData before the normal interface appears at launch, and SHALL complete the comparison without waiting for the next day. A difference found while a write may be missing SHALL be counted as a lost queue and not as a semantic mismatch. When the app moves to the background while shared writes, a comparison or an import are pending, it SHALL request background execution time to finish them. While the migration state records the shared database as the primary store, the order of the write-back follows `primary-store-switch`.

#### Scenario: Two concurrent writes

- **GIVEN** two writes are started at the same time
- **WHEN** both SwiftData writes complete and the shared writes run
- **THEN** the second SwiftData write to run starts after the first one finished, and the shared repository receives the writes in the order in which the SwiftData writes completed

#### Scenario: The app is terminated before a shared write

- **GIVEN** the user saved an order and the app was terminated before its shared write was applied
- **WHEN** the app launches again
- **THEN** a comparison runs without waiting for the next day, the queue loss count increases by 1, and the mismatch count does not change

#### Scenario: A lost write is followed by an applied write

- **GIVEN** one write was lost at the previous termination
- **WHEN** a later write is applied on the shared repository and the app is terminated before the comparison finished
- **THEN** the next launch still runs a comparison, which counts a lost queue

#### Scenario: The app is terminated before a different result is compared

- **GIVEN** a shared write returned a different result and the app was terminated before the requested comparison ran
- **WHEN** the app launches again on the same day
- **THEN** a comparison runs and the mismatch count increases by 1

#### Scenario: The SwiftData write fails before a termination

- **GIVEN** the SwiftData write of an order failed and its sequence was handled
- **WHEN** the app is terminated and launches again
- **THEN** no comparison runs because of that write

---
### Requirement: Divergence is detected per write and by a daily checksum comparison

After every shared write, the result category and the returned content of the shared repository SHALL be compared with those of the SwiftData write, and a difference SHALL be recorded as a `shadowResultMismatch` issue with the operation name, both result codes and the names of the differing fields, and SHALL request a comparison. An outcome that is unknown because the call was cancelled SHALL be recorded as a `shadowResultUnknown` issue, SHALL be treated as a write that may be missing, and SHALL request a comparison. Once per calendar day in the device time zone, after a launch has shown the normal interface or on a return to the foreground, when the stores may be different, and when the user requests it from the status screen, the app SHALL compare both stores: the dataset checksum, the per-record hashes, the control totals per currency, and the results and order of the order, catalog, campaign, order count and reminder link reads. Strings SHALL be compared byte by byte. No result SHALL be sorted again before it is compared, except the orders affected by an edit of reference data, whose order SwiftData does not define and which SHALL be compared by order identifier. New writes SHALL wait only while the SwiftData row snapshot is taken and the SwiftData reads are run; the shared database SHALL be read, and photo hashes SHALL be computed, after the writes resume. Orders whose photos differ SHALL be read again after the held writes were applied, and SHALL be reported only when they still differ. Before any rebuild, a difference SHALL be recorded as a migration issue with the entity, the record identifiers and the names of the differing fields, and without values. While the migration state records the shared database as the primary store, the snapshot, the reads and the checks of the photo files, including the content checks, SHALL be completed on the shared database while new writes wait, because a write that replaces a photo deletes the previous file, SwiftData SHALL be read afterwards, and a difference SHALL be handled as defined by `primary-store-switch`.

#### Scenario: A shared rule diverges

- **GIVEN** a shared repository that leaves the campaign name on orders when a campaign is removed
- **WHEN** a campaign used by orders is removed and the comparison runs
- **THEN** a mismatch issue names the order entity, the identifiers of the affected orders and the campaign names field, without the campaign name

#### Scenario: No comparison twice on the same day

- **GIVEN** a comparison already ran today and the persisted sequences are equal
- **WHEN** the app returns to the foreground again on the same day
- **THEN** no automatic comparison runs

#### Scenario: The app is closed after every use

- **GIVEN** no comparison ran today
- **WHEN** the app launches and shows the normal interface
- **THEN** one comparison runs after the import request

#### Scenario: A photo changes during the comparison

- **GIVEN** a comparison that has taken its snapshot
- **WHEN** the user replaces the photo of an order before its photo hash is computed
- **THEN** the order is read again after the held write was applied, and no mismatch is recorded

#### Scenario: The app stays open past midnight

- **GIVEN** the app stayed in memory since yesterday and no comparison ran today
- **WHEN** the app returns to the foreground
- **THEN** a comparison runs

#### Scenario: A read returns different content

- **GIVEN** a shared repository whose order read omits one order
- **WHEN** the comparison runs
- **THEN** a `shadowReadMismatch` issue names the order read and the identifier of the missing order

---
### Requirement: A mismatch rebuilds the shared database from SwiftData

While the migration state records SwiftData as the primary store, when a comparison finds different data, including a missing or damaged photo file of the shared database, the app SHALL record the differences, the increased mismatch count or queue loss count, and that a rebuild is pending in one transaction, then clear the ledger tables of the shared database in place through the single reset entry point, and import it again from SwiftData. The ledger tables SHALL be cleared only after every record and photo of SwiftData has been read, so a read failure leaves the shared records and the pending rebuild in place. When that record cannot be written, the app SHALL NOT rebuild. When the data is equal and only a write result or a read result differed, the app SHALL increase the mismatch count and SHALL NOT rebuild. This SHALL also hold for a device whose shared database was primary before a landing. Except for a shared database kept as described below, the rebuild SHALL NOT move the shared database directory. Writes that succeed after the rebuild has taken its snapshot SHALL be held and applied in order after the rebuild commits. A comparison that finds no order in SwiftData while the shared database has orders SHALL NOT start a rebuild. After five consecutive imports, rebuilds or comparisons that did not finish, the app SHALL NOT start another one automatically, SHALL write only SwiftData and SHALL show the needs attention state until the user requests a recheck. While the migration state records the shared database as the primary store, a mismatch SHALL NOT clear, move aside or rebuild the shared database, and SHALL be handled by aligning SwiftData as defined by `primary-store-switch`.

When a launch skips the shared database because of repeated terminations and finds no order in SwiftData, or cannot count its orders, the app SHALL remember that the shared database may hold the only copy of the orders. Until both stores are confirmed equal by an import, a comparison or a landing, or the shared database has been moved aside, an import or a rebuild SHALL NOT clear a shared database that has orders or whose orders cannot be counted, unless the user chose to continue empty as defined by "An empty SwiftData store does not erase the shared database". Instead, once SwiftData has an order, the app SHALL record the move of the shared database, SHALL write only SwiftData, and SHALL finish the move and import again at the next launch. While SwiftData has no order, the app SHALL NOT record that move, so that the next launch offers the choice defined for an empty SwiftData store.

#### Scenario: Recovering from a mismatch

- **GIVEN** a recorded checksum mismatch during the shadow period
- **WHEN** the rebuild completes
- **THEN** the checksums of both stores are equal, the mismatch count is 1, the existing photo files were reused, and later writes reach the shared repository again

#### Scenario: Rebuilding after the shared database was primary

- **GIVEN** a device that landed on SwiftData after its shared database had been primary, and a comparison that finds a mismatch
- **WHEN** the rebuild runs
- **THEN** the ledger tables are cleared in place, no directory is moved aside, and the shared database is imported from SwiftData

#### Scenario: A rebuild cannot read SwiftData

- **GIVEN** a pending rebuild, a shared database with one order, and a SwiftData store whose photos cannot be read
- **WHEN** the rebuild runs
- **THEN** the attempt counts as a failure, and the shared order and the pending rebuild are kept

#### Scenario: Interrupted before the tables are cleared

- **GIVEN** the app was terminated after a mismatch was recorded and before the ledger tables were cleared
- **WHEN** the app launches again
- **THEN** the shared database is imported again from SwiftData and the mismatch count does not increase a second time

#### Scenario: A read differs while the data is equal

- **GIVEN** two stores with equal data and a shared order read that returns a different order of the records
- **WHEN** the comparison finishes
- **THEN** the mismatch count increases by 1 and the shared database is not cleared

#### Scenario: Comparisons keep terminating the app

- **GIVEN** the app was terminated during five consecutive comparisons
- **WHEN** the app launches again
- **THEN** the normal interface appears, no comparison and no import run automatically, and the needs attention state is shown

#### Scenario: The rebuild is interrupted

- **GIVEN** the app was terminated after the ledger tables were cleared and before the import committed
- **WHEN** the app launches again
- **THEN** the shared database has no import completion marker, the import runs again from SwiftData, and the SwiftData records are unchanged

#### Scenario: Orders are added after a launch that skipped the shared database

- **GIVEN** a shared database with 12 orders, a SwiftData store without orders, and a launch that skipped the shared database because of repeated terminations
- **WHEN** the user adds order `B0001`, requests a recheck and launches the app again
- **THEN** the 12 orders are kept in a moved-aside directory, and the new shared database contains only `B0001`

#### Scenario: Rechecking while SwiftData still has no order

- **GIVEN** a shared database with 12 orders that has a pending rebuild or no import completion marker, a SwiftData store without orders, and a launch that skipped the shared database because of repeated terminations
- **WHEN** the user requests a recheck and launches the app again
- **THEN** no move is recorded, and the blocking screen shows 0 and 12 orders

#### Scenario: Rechecking a damaged shared database while SwiftData has no order

- **GIVEN** the same launch without a new order, and a shared database that opens and has 12 orders but fails its quick integrity check
- **WHEN** the user requests a recheck and launches the app again
- **THEN** no move is recorded, no directory is moved aside, and the blocking screen lets the user choose

#### Scenario: Both stores are confirmed equal after a launch that skipped the shared database

- **GIVEN** a launch that skipped the shared database and kept it, after which an import, a comparison or a landing confirmed that both stores are equal
- **WHEN** a later comparison finds a mismatch
- **THEN** the shared database is rebuilt in place and no directory is moved aside

#### Scenario: A mismatch after the switch

- **GIVEN** the migration state records the shared database as the primary store
- **WHEN** a comparison finds a mismatch
- **THEN** the shared database is neither cleared nor moved aside, and SwiftData is aligned to it

---
### Requirement: Shadow period statistics are kept across rebuilds

The app SHALL keep the start time of the shadow period, the number of shared writes, the number of comparisons, the number of mismatches, the number of lost queues, and the time and result of the last comparison, and a rebuild SHALL NOT reset them, whether it clears the ledger tables or moves the shared database aside.

#### Scenario: Statistics after a rebuild

- **GIVEN** a shadow period that started ten days ago with one mismatch and one rebuild
- **WHEN** the statistics are read
- **THEN** the start time is ten days ago and the mismatch count is 1

#### Scenario: Statistics after moving the database aside

- **GIVEN** a shadow period with 30 comparisons in a shared database that can still be read
- **WHEN** the user confirms continuing with the data on this device and the shared database is moved aside
- **THEN** the statistics read from the new shared database still show 30 comparisons

---
### Requirement: A device that returns to SwiftData as primary first aligns SwiftData to the shared database

When a build that uses SwiftData as its primary store launches and the migration state records the shared database as the primary store, the app SHALL NOT render the normal interface until a landing procedure has finished. The procedure SHALL write and verify a cold backup, or reuse the backup of the same unfinished landing; restore missing or damaged photo files of the shared database from SwiftData when SwiftData holds bytes with the recorded hash; update the SwiftData store from the shared database in one write that inserts and updates differing records before it removes records the shared database does not have; rewrite photos only for orders whose photo hashes differ, at most 50 orders per SwiftData write; and compare both stores in the verification mode. The name of the cold backup SHALL be recorded before the backup is written. Before a record is removed, the app SHALL record an issue with its entity and identifier, or with its entity and position for reference data. The alignment SHALL refuse to start when the shared database has no import completion marker, or when it has no order while SwiftData has orders. When the recorded primary store must be inferred again first (see `legacy-store-import`), this requirement SHALL apply to the result.

Only when both stores are equal SHALL the app, in one atomic write of the migration state, record SwiftData as the primary store with its own build, the landing time, and that no data of the shared database is left to land, and then start the shadow period writes. The landing time SHALL be later than the recorded time at which the shared database became the primary store, also when the device clock was set back. The numbers of inserted, updated and removed records SHALL be recorded. An interrupted procedure SHALL run again at the next launch. When its preconditions do not hold, or the comparison still differs after a second alignment, the app SHALL keep the migration state unchanged and SHALL show a blocking screen that offers a retry, explains that a newer build can open the data, and shows no ledger content. When two landings have started without finishing, including landings ended by process termination, or when a photo file can be restored from neither store, the blocking screen SHALL also offer to continue with the data on this device, and no landing SHALL start automatically after two unfinished ones. When the migration state has a schema version higher than the build knows, the app SHALL show a blocking screen that asks for a newer build and SHALL NOT write any file.

#### Scenario: Returning to 2.7.0 after writes in a newer build

- **GIVEN** a device whose migration state records the shared database as primary, and the shared database has one order and one photo change that SwiftData lacks
- **WHEN** the 2.7.0 build launches
- **THEN** a preparing screen is shown, a cold backup under `MigrationBackups/landing-<UTC time>/` exists, and the normal interface then shows the order and the changed photo

#### Scenario: The landing is interrupted

- **GIVEN** the app was terminated after the photos of half of the differing orders were written to SwiftData
- **WHEN** the app launches again
- **THEN** the landing runs again, writes only the remaining differences, reuses the cold backup written before the first alignment, and records SwiftData as the primary store when it finishes

#### Scenario: The device clock was set back before the landing

- **GIVEN** the shared database became primary at a time later than the current device time
- **WHEN** the landing finishes and a later comparison finds a mismatch
- **THEN** the shared database is recognized as landed and is rebuilt from SwiftData

#### Scenario: The landing is interrupted after the state was written

- **GIVEN** the app was terminated after the migration state recorded SwiftData as the primary store and before the landing time was written to the migration metadata
- **WHEN** the app launches again
- **THEN** no landing runs, the landing time is written to the migration metadata, and the normal interface shows the SwiftData data

#### Scenario: The landing cannot be verified

- **GIVEN** the comparison still differs after the second alignment
- **WHEN** the landing ends
- **THEN** the migration state still records the shared database as primary, the blocking screen is shown, and the shared database is not rebuilt

#### Scenario: A photo file is missing from the shared database

- **GIVEN** the shared database refers to a photo file that is missing, and SwiftData holds bytes with the same hash
- **WHEN** the landing runs
- **THEN** the file is restored, an issue records the restored file with the order identifier, and the landing finishes

#### Scenario: A photo file is missing from both stores

- **GIVEN** the shared database refers to a photo file of order `A0005` that is missing, and SwiftData has no bytes with that hash
- **WHEN** the landing runs
- **THEN** every other difference is written to SwiftData, the blocking screen names `A0005` and offers to continue with the data on this device

#### Scenario: Two landings were terminated

- **GIVEN** the app was terminated during two landings
- **WHEN** the app launches again
- **THEN** no landing starts, and the blocking screen offers a retry and continuing with the data on this device

#### Scenario: A record is removed by the landing

- **GIVEN** SwiftData has order `A0007` that the shared database does not have
- **WHEN** the landing finishes
- **THEN** an issue records the removal of order `A0007`, and the migration status screen shows one removed record and the name of the cold backup

---
### Requirement: A SwiftData build does not import over a missing shared primary store

When a build that uses SwiftData as its primary store launches and the migration state records the shared database as the primary store, the app SHALL treat the shared database as unavailable when its file does not exist, cannot be opened or fails its quick integrity check, when it has no import completion marker, or when it has no order while SwiftData has orders. When the recorded primary store was inferred while the shared database could not be opened and its migration metadata can now be read, the app SHALL first infer the state again, and this requirement SHALL apply to the result. The existence of the file SHALL be decided before a database driver is created. While the shared database is unavailable, the app SHALL NOT land, align, import or change either store or the migration state, and SHALL show a blocking screen that explains the situation. The blocking screen SHALL offer to continue with the data on this device; only after the user confirms SHALL the app write a cold backup, record SwiftData as the primary store together with the landing time and the target of the move in one atomic write of the migration state, move the shared database directory aside when it exists, and import from SwiftData.

#### Scenario: The shared database file is missing

- **GIVEN** the migration state records the shared database as primary and the shared database directory is missing
- **WHEN** the 2.7.0 build launches
- **THEN** the blocking screen is shown, no import starts, no database file is created, and the migration state is unchanged

#### Scenario: The shared database was never filled

- **GIVEN** the migration state records the shared database as primary, SwiftData has 300 orders, and the shared database is a new empty database without an import completion marker
- **WHEN** the 2.7.0 build launches
- **THEN** the blocking screen is shown and SwiftData still has 300 orders

#### Scenario: The user continues with the data on this device

- **GIVEN** the blocking screen for a missing shared primary store
- **WHEN** the user confirms continuing with the data on this device
- **THEN** a cold backup is written, SwiftData is recorded as the primary store, the import runs, and the normal interface appears

#### Scenario: Continuing is interrupted

- **GIVEN** the user confirmed continuing with the data on this device and the app was terminated after the migration state was written and before the shared database directory was moved
- **WHEN** the app launches again
- **THEN** the move finishes before the root screen appears, no landing runs, the SwiftData records are unchanged, and the import runs

---
### Requirement: A launch that cannot use the shared database still has an exit

When the migration state file is missing, a new one cannot be written, and the available facts show SwiftData as the primary store, the app SHALL show the normal interface, write only SwiftData and leave the shared database unchanged. When the migration state file exists but cannot be read, or the primary store cannot be determined, the app SHALL show a blocking screen, SHALL NOT change the migration state file or either database, and SHALL offer a retry and to continue with the data on this device; continuing SHALL keep the unreadable file under another name. When SwiftData cannot be opened either, the blocking screen SHALL offer only the retry, because recovering SwiftData first and then continuing would move aside a shared database that may be intact, and the app SHALL mark the stores as unverified so that a later launch aligns them before it writes back.

The app SHALL count a launch before it opens or moves the shared database and SHALL reset the count only when that finished. After three consecutive launches that did not finish it, the app SHALL NOT open the shared database: it SHALL show the normal interface when SwiftData is the primary store, and a blocking screen with an exit otherwise. The skipped launch SHALL NOT reset the count. Within one launch, each decision that changes a file SHALL run at most once.

Every blocking screen except the one for a newer migration state SHALL offer at least one action, SHALL show the order counts of both stores, and SHALL mark a count that cannot be read as unavailable. An action SHALL be ignored when the reason for the blocking screen changed after the action was offered.

#### Scenario: The migration state file cannot be read

- **GIVEN** a migration state file that exists and cannot be read
- **WHEN** the app launches
- **THEN** the blocking screen offers a retry and continuing with the data on this device, and no file was written

#### Scenario: Opening the shared database keeps terminating the app

- **GIVEN** SwiftData is the primary store and the last three launches were terminated while the shared database was opened
- **WHEN** the app launches two more times
- **THEN** both launches show the normal interface without opening the shared database

#### Scenario: A repair that keeps failing

- **GIVEN** the landing time cannot be written to the migration metadata
- **WHEN** the app launches
- **THEN** the write is attempted once and the normal interface appears

#### Scenario: Two windows offer different actions

- **GIVEN** two windows that show the same blocking screen
- **WHEN** the user retries in one window, the reason changes, and the user then confirms the earlier action in the other window
- **THEN** the earlier action has no effect

#### Scenario: Neither the migration state file nor SwiftData can be used

- **GIVEN** a migration state file that cannot be read and a SwiftData store that cannot be opened
- **WHEN** the blocking screen appears
- **THEN** it offers only a retry and states that one copy of the data cannot be opened

---
### Requirement: An empty SwiftData store does not erase the shared database

When a build that uses SwiftData as its primary store launches with SwiftData recorded as the primary store, SwiftData has no order, and the shared database has orders, whether or not it has an import completion marker, the app SHALL show a blocking screen with the order counts of both stores before it writes either store, and SHALL offer to continue empty and, when the shared database has an import completion marker, to restore SwiftData from the shared database. An import SHALL check the same condition before it clears the shared database and SHALL refuse to start unless the user chose to continue empty. Restoring SHALL first record the shared database as the primary store and then run the landing procedure, so that an interrupted restore continues at the next launch. Continuing empty SHALL require a second confirmation and SHALL clear the shared database in place. When a comparison finds the same situation while the app runs, the app SHALL record a `legacyStoreEmpty` issue, SHALL show the needs attention state, and SHALL NOT rebuild the shared database.

#### Scenario: The SwiftData store was quarantined

- **GIVEN** a shadow period with 12 orders in both stores, after which the SwiftData store was quarantined and a new empty store was created
- **WHEN** the app launches
- **THEN** the blocking screen shows 0 and 12 orders, and the shared database still has 12 orders

#### Scenario: The user restores the orders

- **GIVEN** the blocking screen for an empty SwiftData store
- **WHEN** the user chooses to restore, the app is terminated after six orders were written, and the app launches again
- **THEN** the landing continues, SwiftData has the 12 orders, and SwiftData is the primary store

#### Scenario: The marker is missing

- **GIVEN** SwiftData has no order, and the shared database has 12 orders and no import completion marker
- **WHEN** the app launches
- **THEN** the blocking screen shows 0 and 12 orders, offers only to continue empty, and no import starts

#### Scenario: The user continues empty

- **GIVEN** the blocking screen for an empty SwiftData store
- **WHEN** the user chooses to continue empty and confirms
- **THEN** both stores have no order and the normal interface appears
