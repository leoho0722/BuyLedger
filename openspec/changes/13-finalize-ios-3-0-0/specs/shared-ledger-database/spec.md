## MODIFIED Requirements

### Requirement: Migration state is kept in key-value tables that survive clearing the ledger

The shared database SHALL keep migration state in a key-value table whose values are strings, and migration issues in a separate table whose entries carry a code, the entity, an identifier or position, and field names only, without names, notes or amounts. New keys SHALL NOT require a schema migration. Three completion markers SHALL state how the ledger was filled: a completed import, a new installation that has no SwiftData store, and an empty ledger that the user chose. Clearing the ledger SHALL delete, in one transaction, every row of the ledger tables, the three completion markers and the keys that describe the imported content, namely the source checksum, the app version and the record counts of the import, the orders whose photos are missing, and the request to rebuild the ledger. It SHALL keep all other migration state and the migration issues, so that a completion marker is present only when the ledger has been filled. When a shared database is moved aside, the keys that describe its content and the primary store SHALL NOT be copied to the database that replaces it, and all other keys, including those that this version does not know, and the migration issues SHALL be copied. The data module SHALL expose clearing only to the migration module and SHALL NOT offer an operation that deletes the database file.

#### Scenario: Clearing after a failed import

- **GIVEN** the migration state records two consecutive import failures and one migration issue
- **WHEN** the ledger is cleared
- **THEN** no ledger table has rows, the failure count is still two, and the issue is still recorded

#### Scenario: Clearing a filled ledger

- **GIVEN** a ledger with orders and an import completion marker
- **WHEN** the ledger is cleared
- **THEN** the order table is empty, no completion marker and no key that describes the imported content is present, and every other key is kept

### Requirement: Repository writes match the Swift services

The shared repositories SHALL provide one operation for each operation that the Swift `OrderService`, `CampaignService` and `LookupService` had, with the same name, the same failure cases, the same returned content and the same resulting data, with photo parameters and photo results expressed as file paths. Those Swift services have been removed, so their behavior is defined by the results that were recorded from them. Orders SHALL be read by date in descending order and campaigns by open date in descending order, and records with equal dates SHALL be ordered by identifier in ascending byte order. The catalog SHALL be ordered by the injected name collator, and callers SHALL NOT need to sort any read again. Names SHALL be matched, checked for conflicts and counted by Unicode canonical equivalence in every operation, including the operations in which the Swift services compared the stored bytes in a database query, and SHALL be stored and returned unchanged. When a name matches an existing category, payment method, order source, reconciliation status or fee item, the record SHALL keep its stored form, and the references that the operation rewrites SHALL use that stored form. A campaign, which is identified by its identifier, SHALL store its name in the submitted form. The fee and payment method names in the settings submitted by an order source edit SHALL be stored in the submitted form, except that merging into an existing order source SHALL keep the settings that the existing order source already stores. A payment method added to the accepted payment methods of an order source SHALL use the stored form of that payment method. The recorded scenarios SHALL NOT contain two names that differ only in their Unicode form, because the Swift services treated them as equal in some operations and as different in others, and SHALL NOT contain a write that the shared repositories reject and the Swift services did not: a write that is based on outdated content, a write that changes an order, a campaign or a lookup item that does not exist, a campaign saved under the name of another campaign, or a reminder saved for a campaign that does not exist. The Swift services accepted these writes, so no comparable result was recorded for them. Each write operation SHALL run in one database transaction and SHALL return failures as values. The shared repositories SHALL differ from the recorded services in four cases: an order write that is based on outdated content SHALL be rejected as defined by "A whole-order save is checked against the content it was based on" and "A status update changes one field inside its transaction", a write of a campaign or a lookup item that is based on outdated content SHALL be rejected as defined by "Campaigns and lookup items are written on top of the content the caller saw", saving a campaign under the name of another campaign and saving a reminder for a campaign that was deleted SHALL be rejected inside the write transaction with an outcome of their own, and an operation that rewrites an order whose stored values cannot be parsed SHALL fail as a whole and name that order. Renaming or removing reference data SHALL update the affected orders through the shared order transformations. The currency metadata repository SHALL provide only data primitives, namely reading the last update time, replacing all records and reading all records, and SHALL NOT decide staleness or access the network. The fixture subject `repository-scenarios` SHALL hold sequences of operations with their results, including the returned content, and the final dataset snapshot. They were recorded from the Swift services running on an in-memory SwiftData store before those services were removed, and the Kotlin repositories SHALL reproduce every result and snapshot on every target. The fixture SHALL NOT be recorded again; a change of a write rule SHALL change the expected results in the same pull request, and a check SHALL fail when a scenario is missing.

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

### Requirement: Every change of the ledger content advances one change sequence

The shared database SHALL provide one change sequence that only increases and that says nothing about what changed. It SHALL advance after a ledger write has changed the database and before the next ledger write starts, after the ledger was imported or cleared, and after the database was opened, created, closed or moved aside. A write that changed nothing, that is, one that inserted, rewrote and deleted no row, SHALL NOT advance it, and neither SHALL statistics, migration records or cached currency metadata; rewriting a row with the same content counts as a change. Every reader of the ledger SHALL use this one sequence to decide whether its content is current.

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

#### Scenario: Recording statistics

- **WHEN** the outcome of an import is recorded in the migration state
- **THEN** the change sequence stays the same

#### Scenario: Importing the ledger

- **WHEN** an import commits
- **THEN** the change sequence increases, and a reader that reads afterwards receives the imported orders
