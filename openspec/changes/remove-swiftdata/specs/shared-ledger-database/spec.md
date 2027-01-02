## ADDED Requirements

### Requirement: Schema version 2 removes the migration tables and keeps the ledger

Schema version 2 of the shared database SHALL NOT contain the tables `MigrationMeta` and `MigrationIssue`. The upgrade from version 1 SHALL remove these two tables and SHALL NOT change any other table, row or photo file. Both platforms SHALL use the same upgrade.

#### Scenario: Upgrading a filled ledger

- **GIVEN** a ledger of schema version 1 with orders, reference data, campaigns, reminder links, photo rows and currency metadata, and with rows in both migration tables
- **WHEN** the database is opened by this version
- **THEN** the schema version is 2, both migration tables are absent, and every row of every other table equals the row before the upgrade

#### Scenario: A build that only knows version 1 opens the ledger

- **GIVEN** a ledger that was upgraded to version 2
- **WHEN** 3.0.0 (432) opens it
- **THEN** it reports a newer schema and does not change the file

---
### Requirement: Every ledger write passes through one ledger writer

Every write that changes orders, campaigns, campaign reminder links or reference data SHALL pass through one ledger writer. The ledger writer SHALL perform one write at a time, in the order in which the writes arrive, and the data module SHALL offer other modules no way to perform such a write without it. Writing a whole ledger at once, which only debug builds do, and the cached currency metadata SHALL keep their own entry points. After the write the ledger writer SHALL report whether the shared database changed, and readers SHALL be told that the data changed only after that write was committed and before the next write starts. The ledger writer SHALL persist no sequence and SHALL provide no exclusive section.

Cancelling the caller SHALL NOT stop a requested write, and the caller SHALL receive the actual result. An unexpected failure of one write SHALL be reported to its caller and SHALL NOT keep later writes from running. While the shared database is closed, a write SHALL fail with the unavailable failure without waiting. When the app moves to the background while writes are pending, it SHALL request background execution time to finish them, including the writes that a closed shared store has started.

#### Scenario: Two concurrent writes from different callers

- **WHEN** two writes are started at the same time from different shared stores
- **THEN** their shared database transactions run one after the other and the final content of every table equals the result of the same operations run in commit order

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

## MODIFIED Requirements

### Requirement: The shared database represents every ledger record without loss

The shared database SHALL store every order, category, payment method, order source with its fee values and accepted payment methods, reconciliation status, campaign, campaign reminder link and fee item of the domain model, so that every value written can be read back equal field by field, including the order of items, fee entries, categories, campaigns, merged source identifiers and photos within an order. The identifier of an order item SHALL be kept as it was written. Text containing U+0000 SHALL be refused with a save failure instead of being truncated. Monetary values, rates and ratios SHALL be stored as canonical decimal strings, instants as integer milliseconds since the Unix epoch, and enumerations as fixed raw value strings. Tables and columns SHALL use CamelCase names. Campaign reminder links SHALL have no uniqueness constraint. A stored value that cannot be parsed, or an enumeration value that matches no known case, SHALL fail the read and SHALL NOT be replaced by a default.

#### Scenario: Writing and reading back an order

- **GIVEN** an order with three items, two fee entries, two categories, two campaigns, two merged source identifiers and two photos
- **WHEN** the order is saved and read back through the order repository
- **THEN** every field equals the saved value and every list keeps its order

#### Scenario: A stored amount that cannot be parsed

- **GIVEN** an order whose stored charged amount is the text `abc`
- **WHEN** the orders are fetched
- **THEN** the repository returns a data corruption failure that names the order identifier instead of substituting zero

#### Scenario: A stored status that matches no known case

- **GIVEN** an order whose stored payment receipt status is the text `legacy-status`
- **WHEN** the orders are fetched
- **THEN** the repository returns a data corruption failure that names the order identifier and the field, and no order is returned with a substituted status

---
### Requirement: Orders reference reference data by name

Orders SHALL reference categories, payment methods, order sources, reconciliation statuses, campaigns and fee items by name, without foreign keys to those tables, so that an order referring to a name that no longer exists is stored as it is. The child rows of an order SHALL reference the order through a foreign key with cascading deletion. Order identifiers, campaign identifiers, and the names of categories, payment methods, order sources, reconciliation statuses and fee items SHALL be unique by exact comparison; campaigns SHALL be identified by their identifier, and the database SHALL NOT enforce unique campaign names, because campaigns that shared a name before the uniqueness rule of `campaign-management` SHALL remain readable and editable. Rejecting a new duplicate campaign name SHALL stay with the caller that saves the campaign.

#### Scenario: An order refers to a missing category

- **GIVEN** no category named `Item 9` exists
- **WHEN** an order with the category `Item 9` is saved
- **THEN** the save succeeds and the order reads back with the category `Item 9`

#### Scenario: Removing an order

- **WHEN** an order with items, fee entries and photos is removed
- **THEN** none of its child rows remain

---
### Requirement: Order photos are stored once per content hash

Each order photo SHALL be stored as one file in the photo directory named by the lowercase hexadecimal SHA-256 of its bytes, and the database SHALL store only the order, the position, the hash and the byte count. Photos SHALL enter and leave the shared module as file paths: a caller SHALL hand over a new photo as the path of a staging file in the photo directory, which the photo store SHALL hash as a stream and atomically move to the hash name, and photo reads SHALL return file paths with their hashes and byte counts. A path that does not lie directly in the staging directory SHALL be refused with a failure before any file or row changes. Placing files, the transaction that references them, deleting files that lost their last reference, and cleanup SHALL run in one critical section per database, so that they never interleave. A photo file SHALL be deleted only after the transaction that removed its last reference has committed and a fresh check inside the critical section finds no reference. The contents and the directory entry of a placed photo SHALL be flushed to the storage device before the transaction that references it commits, and every database connection SHALL be configured so that a commit returns only after its contents are flushed to the storage device, so that a power loss never restores a reference to a deleted file. A failure while checking references or deleting files after the commit SHALL NOT change the result of the write, and SHALL leave the file for cleanup. Cleanup SHALL run only when the caller requests it, SHALL NOT run as part of opening a database, so that opening never changes the photo directory, and SHALL delete only unreferenced hash files older than seven days and staging files older than one day. When a file with the same hash name already exists, the photo store SHALL keep it if its size matches and SHALL replace it atomically with the staging file otherwise; when the caller requires verification, it SHALL also recompute the hash of the existing file and replace it on a difference. The photo store SHALL offer a restore operation that places a staging file under an expected hash only when the hash of the staging file equals the expected hash.

#### Scenario: Two orders share a photo

- **GIVEN** two orders that contain the same photo bytes
- **WHEN** both orders are saved
- **THEN** the photo directory contains one file for those bytes, and removing one order leaves the file in place while removing both deletes it

#### Scenario: Interruption between the file and the rows

- **GIVEN** a photo file was moved into place eight days ago but the transaction that references it failed
- **WHEN** the database is opened again and cleanup is requested
- **THEN** opening deletes nothing, and cleanup deletes the unreferenced file and any staging file older than one day, and no photo row refers to a missing file

#### Scenario: A commit waits for the storage device

- **GIVEN** a database opened with the iOS driver
- **WHEN** the settings of the connection used by transactions and of the connection used by other reads are inspected
- **THEN** both use write-ahead logging, full synchronization and full flushing to the storage device

#### Scenario: A stored photo is handed over as a staging file

- **GIVEN** an order with a stored photo
- **WHEN** the path of that stored photo is handed over as the staging file of another order
- **THEN** the write fails, no row changes, and the photo of the first order can still be read

#### Scenario: Checking references fails after the commit

- **GIVEN** an order whose photo is replaced and a reference check that fails after the commit
- **WHEN** the write returns
- **THEN** it reports success, the order refers to the new photo, and the replaced file is still in the directory

#### Scenario: Cleanup does not race a write

- **GIVEN** a write has moved its photo into place and has not yet committed its rows
- **WHEN** cleanup is requested at the same moment
- **THEN** cleanup waits for the write, and after both finish the photo file exists and is referenced

#### Scenario: Another transaction reuses a photo that lost its last reference

- **GIVEN** transaction T1 removes the last reference to hash `H` and transaction T2 saves an order with a staging file whose hash is `H`, or, when T2 runs first, an order that reuses hash `H`
- **WHEN** both transactions finish in either order
- **THEN** the file for `H` exists and is referenced by the order saved in T2

#### Scenario: Restoring a missing photo file

- **GIVEN** a photo row with hash `H` whose file is missing
- **WHEN** a staging file whose hash is `H` is restored, and then a staging file with another hash is restored for `H`
- **THEN** the first restore places the file and the photos of the order can be read again, and the second restore fails and leaves the file unchanged

#### Scenario: A damaged file is replaced during a verified adoption

- **GIVEN** a file named `H` whose bytes changed while its size stayed the same
- **WHEN** a staging file whose hash is `H` is adopted with verification required
- **THEN** the damaged file is replaced, and the SHA-256 of the file in the photo directory equals `H`

---
### Requirement: One handle owns the database connection and can be closed and reopened

The data module SHALL own the database connection in one handle, and every repository SHALL obtain the connection from that handle for each operation and SHALL NOT keep it. Opening SHALL be split into two operations: opening an existing database, which SHALL decide by the existence of the file and by the schema version stored in it before the ledger database is opened, SHALL report a missing file as missing without creating any file, SHALL report a file in which no schema was ever created as missing without creating a table, except that it SHALL report both as lost content when photo files exist or when the file is missing or empty while its write-ahead log has content, SHALL NOT open an empty file, and SHALL report a file that cannot be read or that has a newer schema version as a value; and creating a new database, which SHALL refuse when a file that has a schema or cannot be read exists, SHALL complete a file in which no schema was created, and SHALL be available only to code that opts in to the ledger lifecycle operations. Opening an existing database with an older schema version SHALL upgrade it in one transaction, and a failed upgrade SHALL leave the file with its previous schema version and content. The result for a file that cannot be read SHALL state whether SQLite reported the file as damaged, the file was only not opened this time, or the file is intact and its upgrade did not complete, and the integrity check SHALL distinguish a check that found damage from a check that did not complete. Both operations SHALL report success only after a query on the database has succeeded. Closing the handle SHALL wait for running operations; while it is closed, repository operations SHALL return an unavailable failure as a value. After the handle is opened again, existing repository instances SHALL use the new connection. No failure while opening or checking a damaged file SHALL terminate the process.

#### Scenario: Opening a missing database

- **GIVEN** a location without a database file
- **WHEN** an existing database is opened there
- **THEN** the result is missing and no file or directory was created

#### Scenario: The directory is moved while the app runs

- **GIVEN** an open database with one order and an order repository that has already been used
- **WHEN** the handle is closed, the database directory is renamed, a new database is created at the original location, and the same repository instance saves another order
- **THEN** the new order is in the new database and the renamed database still contains only the first order

#### Scenario: Opening a truncated file

- **GIVEN** a database file that was truncated
- **WHEN** an existing database is opened there
- **THEN** the result reports an unreadable database and the process continues

#### Scenario: Creation was interrupted

- **GIVEN** a database file of 0 bytes
- **WHEN** an existing database is opened there, and a new database is then created there
- **THEN** the first result is missing and no ledger table was created by it, and the creation succeeds

#### Scenario: The database was written by a newer version

- **GIVEN** a database file whose schema version is higher than the version of this build
- **WHEN** an existing database is opened there
- **THEN** the result reports a newer schema and the file is not migrated

#### Scenario: The app was terminated while the database was open

- **GIVEN** a database file and its write-ahead log with 50 orders, copied while the connection was open
- **WHEN** an existing database is opened at the location of the copy
- **THEN** all 50 orders are read

#### Scenario: The database file lost its content

- **GIVEN** a database file of 0 bytes and a photo file in the photo directory
- **WHEN** an existing database is opened there
- **THEN** the result reports lost content, and the database file and the photo file are unchanged

#### Scenario: The database file is missing but photos remain

- **GIVEN** no database file and a photo file in the photo directory
- **WHEN** an existing database is opened there
- **THEN** the result reports lost content, no database file is created, and the photo file is unchanged

#### Scenario: The system cannot open the file

- **GIVEN** a database location that the system cannot open as a file
- **WHEN** an existing database is opened there
- **THEN** the result reports an unreadable database that was not opened this time, and does not report damage

#### Scenario: The integrity check does not complete

- **GIVEN** an open database whose integrity check fails with an error that is not corruption
- **WHEN** the integrity check runs
- **THEN** the result is not completed, and it differs from the result for a damaged file

#### Scenario: The upgrade does not complete

- **GIVEN** a database file of schema version 1 with orders, and an upgrade that fails with an error that is not corruption
- **WHEN** an existing database is opened there
- **THEN** the result reports that the upgrade did not complete, and the file still has schema version 1 with the same content

#### Scenario: A damaged file with an older version

- **GIVEN** a damaged database file of schema version 1
- **WHEN** an existing database is opened there and SQLite reports corruption during the upgrade
- **THEN** the result reports damage, and does not report an upgrade that did not complete

---
### Requirement: Every change of the ledger content advances one change sequence

The shared database SHALL provide one change sequence that only increases and that says nothing about what changed. It SHALL advance after a ledger write has changed the database and before the next ledger write starts, after a whole ledger was written at once, and after the database was opened, created, closed or moved aside. A write that changed nothing, that is, one that inserted, rewrote and deleted no row, SHALL NOT advance it, and neither SHALL cached currency metadata; rewriting a row with the same content counts as a change. Every reader of the ledger SHALL use this one sequence to decide whether its content is current.

#### Scenario: A write that changes the ledger

- **GIVEN** a reader that observes the change sequence
- **WHEN** a campaign is renamed
- **THEN** the sequence increases by 1 before the next write starts

#### Scenario: A write that is rejected

- **WHEN** an order is saved with an outdated base, or a new order uses an existing identifier
- **THEN** the change sequence stays the same

#### Scenario: A write that changes nothing

- **WHEN** a fee item that does not exist is removed, or a category that already exists is added
- **THEN** the write succeeds and the change sequence stays the same

#### Scenario: Storing currency metadata

- **WHEN** new currency codes are stored in the cache
- **THEN** the change sequence stays the same

#### Scenario: Writing a whole ledger at once

- **WHEN** the seed data of a test is written to the ledger
- **THEN** the change sequence increases, and a reader that reads afterwards receives the seeded orders

## REMOVED Requirements

### Requirement: Migration state is kept in key-value tables that survive clearing the ledger

**Reason**: The import and the switch that used these tables are removed.
**Migration**: Schema version 2 drops both tables, as "Schema version 2 removes the migration tables and keeps the ledger" defines.
