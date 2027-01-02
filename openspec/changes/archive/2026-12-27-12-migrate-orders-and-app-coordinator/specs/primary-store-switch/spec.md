## MODIFIED Requirements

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
