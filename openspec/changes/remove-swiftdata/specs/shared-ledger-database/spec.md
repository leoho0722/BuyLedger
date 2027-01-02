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

### Requirement: Repository writes match the Swift services

The shared repositories SHALL provide one operation for each operation that the Swift `OrderService`, `CampaignService` and `LookupService` had, with the same name, the same failure cases, the same returned content and the same resulting data, with photo parameters and photo results expressed as file paths. Those Swift services have been removed, so their behavior is defined by the results that were recorded from them. Orders SHALL be read by date in descending order and campaigns by open date in descending order, and records with equal dates SHALL be ordered by identifier in ascending byte order. The catalog SHALL be ordered by the injected name collator, and callers SHALL NOT need to sort any read again. Names SHALL be matched, checked for conflicts and counted by Unicode canonical equivalence in every operation, including the operations in which the Swift services compared the stored bytes in a database query, and SHALL be stored and returned unchanged. When a name matches an existing category, payment method, order source, reconciliation status or fee item, the record SHALL keep its stored form, and the references that the operation rewrites SHALL use that stored form. A campaign, which is identified by its identifier, SHALL store its name in the submitted form. The fee and payment method names in the settings submitted by an order source edit SHALL be stored in the submitted form, except that merging into an existing order source SHALL keep the settings that the existing order source already stores. A payment method added to the accepted payment methods of an order source SHALL use the stored form of that payment method. The recorded scenarios SHALL NOT contain two names that differ only in their Unicode form, because the Swift services treated them as equal in some operations and as different in others, and SHALL NOT contain a write that the shared repositories reject and the Swift services did not: a write that is based on outdated content, a write that changes an order, a campaign or a lookup item that does not exist, a campaign saved under the name of another campaign, or a reminder saved for a campaign that does not exist. The Swift services accepted these writes, so no comparable result was recorded for them. Each write operation SHALL run in one database transaction and SHALL return failures as values. The shared repositories SHALL differ from the recorded services in four cases: an order write that is based on outdated content SHALL be rejected as defined by "A whole-order save is checked against the content it was based on" and "A status update changes one field inside its transaction", a write of a campaign or a lookup item that is based on outdated content SHALL be rejected as defined by "Campaigns and lookup items are written on top of the content the caller saw", saving a campaign under the name of another campaign and saving a reminder for a campaign that was deleted SHALL be rejected inside the write transaction with an outcome of their own, and an operation that rewrites an order whose stored values cannot be parsed SHALL fail as a whole and name that order. Renaming or removing reference data SHALL update the affected orders through the shared order transformations. The currency metadata repository SHALL provide only data primitives, namely reading the last update time, replacing all records and reading all records, and SHALL NOT decide staleness or access the network. The fixture subject `repository-scenarios` SHALL hold sequences of operations with their results, including the returned content, and the final dataset snapshot. The snapshot SHALL have one line for each record with the stored attributes of that record, and a test SHALL fail when a stored attribute has no counterpart in the line. Attributes left out on purpose SHALL be listed in that test with the reason. They were recorded from the Swift services running on an in-memory SwiftData store before those services were removed, and the Kotlin repositories SHALL reproduce every result and snapshot on every target. The fixture SHALL NOT be recorded again; a change of a write rule SHALL change the expected results in the same pull request, and a check SHALL fail when a scenario is missing.

#### Scenario: Creating an order with an existing identifier

- **GIVEN** an order with identifier `A0001` exists
- **WHEN** another order with identifier `A0001` is created
- **THEN** the repository returns the identifier collision failure for `A0001` and the stored orders are unchanged, as in the recorded Swift scenario

#### Scenario: Renaming a fee item used by orders

- **GIVEN** orders that contain fee entries named `Fee A` and `Fee B` with the same calculation, rate base and rounding
- **WHEN** the fee item `Fee B` is renamed to `Fee A`
- **THEN** the final dataset snapshot equals the snapshot recorded from the Swift services for the same scenario

#### Scenario: A name stored in two Unicode forms

- **GIVEN** a payment method whose name is stored in NFC and an order that stores the same name in NFD
- **WHEN** the orders of the payment method are counted and the payment method is renamed
- **THEN** the count includes the order and the order carries the new name

#### Scenario: Merging into a name stored in another Unicode form

- **GIVEN** a payment method stored in NFD and an order that refers to a payment method `old`
- **WHEN** `old` is renamed to the NFC form of the stored name
- **THEN** one payment method remains with its NFD form, and the order refers to the NFD form

#### Scenario: Renaming a campaign to another Unicode form

- **GIVEN** a campaign stored in NFC and an order that carries its name in NFC
- **WHEN** the campaign is renamed to the NFD form of the same name
- **THEN** the campaign is stored in NFD, and the order keeps the NFC form

#### Scenario: Renaming a category used by a damaged order

- **GIVEN** an order `A0001` that uses the category `Snacks` and whose stored charged amount cannot be parsed
- **WHEN** `Snacks` is renamed
- **THEN** the operation fails and names `A0001`, and the category and all orders are unchanged

#### Scenario: A read returns a different order

- **GIVEN** the Kotlin order fetch returns orders in a different order than the Swift service
- **WHEN** the Kotlin repository scenario tests run
- **THEN** the scenario that fetches orders fails on the returned content

#### Scenario: Orders with the same date

- **GIVEN** orders `A0003`, `A0001` and `A0002` saved in that sequence with the same date
- **WHEN** the orders are fetched
- **THEN** they are returned as `A0001`, `A0002`, `A0003`, as in the recorded Swift scenario

#### Scenario: A Kotlin write rule diverges

- **GIVEN** the Kotlin campaign removal no longer removes the campaign name from orders
- **WHEN** the Kotlin repository scenario tests run
- **THEN** the scenario for campaign removal fails and names the first differing record

#### Scenario: Saving an order with its photos

- **GIVEN** an order `A0009` with one photo
- **WHEN** it is saved with another photo and its stored content as the base
- **THEN** the order has only the new photo, as in the recorded Swift scenario

#### Scenario: A stored attribute is missing from the snapshot

- **GIVEN** a new attribute of the stored order that neither the snapshot line nor the list of attributes left out on purpose contains
- **WHEN** the Kotlin tests run
- **THEN** a test fails and names the attribute

---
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

The data module SHALL own the database connection in one handle, and every repository SHALL obtain the connection from that handle for each operation and SHALL NOT keep it. Opening SHALL be split into two operations: opening an existing database, which SHALL decide by the existence of the file and by the schema version stored in it before the ledger database is opened, SHALL report a missing file as missing without creating any file, SHALL report a file in which no schema was ever created as missing without creating a table, except that it SHALL report both as lost content when photo files exist or when the file is missing or empty while its write-ahead log has content, SHALL NOT open an empty file, and SHALL report a file that cannot be read or that has a newer schema version as a value; and creating a new database, which SHALL refuse when a file that has a schema or cannot be read exists, SHALL complete a file in which no schema was created, and SHALL be available only to code that opts in to the ledger lifecycle operations. Opening an existing database with an older schema version SHALL first run a quick integrity check through a connection that does not upgrade the file, SHALL NOT upgrade a file that does not pass it, and SHALL then upgrade the file in one transaction; a failed upgrade SHALL leave the file with its previous schema version and content. The result for a file that cannot be read SHALL state whether SQLite reported the file as damaged, the file was only not opened this time, or the check passed and the upgrade did not complete, and the integrity check SHALL distinguish a check that found damage from a check that did not complete. Both operations SHALL report success only after a query on the database has succeeded. Closing the handle SHALL wait for running operations; while it is closed, repository operations SHALL return an unavailable failure as a value. After the handle is opened again, existing repository instances SHALL use the new connection. No failure while opening or checking a damaged file SHALL terminate the process.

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

- **GIVEN** a database file of schema version 1 with a damaged page that the upgrade does not read
- **WHEN** an existing database is opened there
- **THEN** the result reports damage, and the file still has schema version 1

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
