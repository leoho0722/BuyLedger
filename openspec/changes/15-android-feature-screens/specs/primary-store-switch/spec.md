## MODIFIED Requirements

### Requirement: The switch happens only when both stores match

The switch procedure SHALL run only for a legacy store that is waiting for import, before the root screen loads any data and while the preparing screen is shown. Before it starts, the app SHALL run the quick integrity check on an existing shared database; a damaged one SHALL be moved aside and kept so that a new import can fill a new database. When the check does not complete, the app SHALL NOT treat the database as damaged, SHALL NOT move it aside by itself and SHALL NOT start the switch procedure; it SHALL show a blocking screen that offers a retry, which runs the check again, and, when the SwiftData orders can be counted, moving the shared database aside after a confirmation. When the limit of kept copies does not allow that, or the shared database is damaged and has orders while SwiftData has no order or its orders cannot be counted, the app SHALL NOT start the switch procedure and SHALL show the blocking screen defined by "A build from 3.0.0 on never shows the ledger from SwiftData"; for the limit, that screen SHALL state that too many copies are kept, and a retry by the user SHALL move the damaged database aside and switch in the same launch. The app SHALL complete the import if it has not completed and SHALL compare both stores by the dataset checksum, the per-record hashes, the control totals and the read results. When the import cannot start or fails, the app SHALL abort the switch. After every aborted switch the app SHALL show the same blocking screen with the reason. An aborted switch SHALL record a `primarySwitchAborted` issue when the shared database is open; when it is not open, the reason SHALL be shown on the blocking screen and the status screen and sent in the diagnostic summary only.

When both stores are equal, the app SHALL copy the cached currency metadata into the shared database unless the shared copy is newer, then write the migration state in one atomic write with the shared database as the primary store, as holding data that has not been landed, with the switch time and with the retirement of the legacy store, whose write-back stop time and data date are the switch time, then record the same switch time, the checksum and the same retirement in one transaction of the migration metadata, and use the shared database as the primary store. No state in which the switch is recorded without the retirement SHALL exist in the migration state file, except on a device without a SwiftData store file, which records no retirement. The switch time SHALL be later than every landing time recorded in the migration state and in the migration metadata, also when the device clock moved backwards. When the migration state can be neither written nor restored to its previous content, the app SHALL show the blocking screen for an unavailable state file, and a retry SHALL continue from the content that the file actually has. When the app launches with a recorded switch whose time is missing from the migration metadata or later than the one there, it SHALL write the recorded time and the recorded retirement to the migration metadata, provided that the shared database has one of the three completion records. When it records a switch and on every launch with a recorded switch, the app SHALL remove the attempt count, the backup name and the stop reason of an unfinished landing.

When the stores differ, the app SHALL record the differences, clear the shared database in place and import it again from SwiftData, and compare again; when they still differ, the app SHALL abort the switch and record the source checksum of the attempt. When the datasets are equal and only the read results or the control totals differ, the app SHALL abort the switch without rebuilding. After an aborted or interrupted switch, the app SHALL retry once on each cold launch and SHALL rebuild only when the SwiftData checksum differs from the recorded source checksum; a retry that the user requests SHALL rebuild once although the checksum is unchanged. The automatic retry SHALL stop after three consecutive import failures or five consecutive interruptions until the user retries.

When SwiftData has no order or its store file does not exist while the shared database has orders, the app SHALL NOT clear or import before the user has chosen on a blocking screen that shows the order count of each existing store. The screen SHALL offer to use the shared database only when it has one of the three completion records, because an incomplete one cannot replace the ledger. A shared database that fails the quick integrity check or whose check does not complete SHALL NOT be offered; the app SHALL show the blocking screen for an unreadable shared database instead, which offers a retry and moving the shared database aside after a confirmation. Using the shared database SHALL copy the cached currency metadata as the switch does, SHALL continue when that copy fails, and SHALL record the switch and the retirement of the legacy store without writing SwiftData. Because this choice compares nothing, the data date SHALL be the last time at which both stores were known to be equal, or otherwise the time of the empty start, and the choice SHALL change nothing and SHALL say so when neither time is recorded. A device without a SwiftData store file SHALL record no retirement. Continuing without restoring SHALL require a second confirmation and SHALL move the shared database aside and keep it, whether or not the SwiftData store file exists, before the procedure continues with a new shared database; no order and no photo SHALL be cleared. When SwiftData waits for import and the available capacity is not enough for that import, the app SHALL state how much is needed and SHALL change nothing. The preparing screen SHALL state from its start that the app has to stay open and SHALL NOT offer to skip.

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

#### Scenario: The integrity check does not complete

- **GIVEN** a shared database that opens and whose quick integrity check reports an error instead of a result
- **WHEN** the app launches, either before the switch or with the shared database as the primary store
- **THEN** a blocking screen offers a retry and does not state that the ledger may be incomplete, nothing is moved aside and no switch is recorded, and the retry runs the check again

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

This requirement applies after an inferred primary store has been inferred again under "The primary store is decided by the migration state". While the migration state records the shared database as the primary store, when the shared database does not exist, cannot be opened, fails its quick integrity check, cannot complete that check, or records neither a completed import, nor the absence of legacy data, nor an empty start, or when its launch was interrupted three times in a row, the app SHALL NOT create a database in its place and SHALL show the persistence failure screen with a message that states why the ledger cannot be used, without naming a database, and that moving it aside keeps its files, SHALL record a fault-level diagnostic, SHALL NOT fall back to showing SwiftData data, SHALL NOT open SwiftData, and SHALL NOT import automatically. A failed check SHALL be described as a ledger that needs the attention of the user because some of its contents may be incomplete. A file that cannot be opened and a check that does not complete SHALL both be described as a ledger that could not be opened this time, and SHALL NOT be described as incomplete or damaged. The existence of the file SHALL be decided before a database driver is created. A retry SHALL open the shared database once more. Moving the shared database aside SHALL require explicit confirmation and SHALL use the single reset entry point and move rather than delete the files, including the order photos. After the confirmation, the app SHALL first record in one atomic write of the migration state that the shared database is no longer the primary store, together with the target of the move, and SHALL move the directory only afterwards, so that an interruption between the two steps never leaves an empty database recorded as the primary store; it SHALL NOT record a rollback landing and SHALL keep the recorded retirement. When the reason is three interrupted launches in a row, the app SHALL rename the directory without opening the old database, SHALL write the retirement records of the migration state into the new database, and SHALL record there that the other migration records were not carried over. An interrupted move SHALL be finished at the next launch before the launch path is decided, except as defined by `legacy-store-import` for a move that renames the files without opening them. The app SHALL then decide the launch path again: a device with a retired legacy store continues as stated in "A retired legacy store is imported again only at the user's request", a device whose legacy store is waiting for import runs the switch procedure, and a device without a legacy store starts with an empty ledger and does not show the recovery screen. The confirmation SHALL state whether the user then chooses how to start, the legacy store is imported, or an empty ledger follows. Moved-aside directories SHALL be found by their directory name rather than from a list in the migration state.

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
