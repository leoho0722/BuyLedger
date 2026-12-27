## Purpose

定義跨平台共用帳本資料庫 `BuyLedger-shared.db` 的結構、照片檔案的存放與跨平台傳遞方式、遷移狀態表、Kotlin repository 的寫入語意、過期內容的處理，以及資料變更如何通知讀取端。不涵蓋舊 SwiftData 資料的匯入 (見 `legacy-store-import`)、寫入的先後順序與寫回 (見 `primary-store-switch`)，也不涵蓋資料集 checksum 的計算規則 (見 `ledger-dataset-checksum`)。

## ADDED Requirements

### Requirement: A whole-order save is checked against the content it was based on

Every operation that stores the whole content of an existing order SHALL take the content that the caller read before editing as its base, and SHALL compare that base with the stored order inside the transaction that performs the write. It SHALL write only when both are equal. The comparison SHALL cover every stored field except the photos, and SHALL ignore the letter case of item identifiers. In shared code two dates are equal only when they are the same instant; the entry point for Swift SHALL also treat dates that differ by at most one millisecond as equal and SHALL then keep the stored date, because Swift converts dates through floating-point seconds.

When the base differs, or when the order no longer exists, the operation SHALL change no row and no stored photo and SHALL return a conflict that carries the current order, or no order when it was deleted. The staged photo files SHALL stay in place for the caller to remove. A merge SHALL first check the identifier of the new order and SHALL then compare every source order with the content that the merge was calculated from; when any source differs or no longer exists, it SHALL write nothing and SHALL return the current content of the sources that still exist. No operation SHALL insert an order through a save, and no operation SHALL store the whole content of an existing order without a base.

#### Scenario: Saving with an outdated base

- **GIVEN** an order `A0001` that was read with the category `Snacks`, after which the category was renamed to `Food`
- **WHEN** `A0001` is saved with new notes and the content read earlier as its base
- **THEN** the save returns a conflict that carries `A0001` with the category `Food`, and the stored order keeps its notes

#### Scenario: Saving an order that was deleted

- **GIVEN** an order `A0001` that was read and then removed
- **WHEN** `A0001` is saved with the content read earlier as its base
- **THEN** the save returns a conflict without a current order, and no order `A0001` exists

#### Scenario: Saving an unchanged order from Swift

- **GIVEN** an order whose date loses one millisecond when it is converted to Swift and back, and whose item identifiers are stored in lowercase
- **WHEN** the order is read through the Swift order service and saved with the read content as both the order and the base
- **THEN** the save succeeds, and the stored date and item identifiers are unchanged

#### Scenario: A merge source changed

- **GIVEN** a merge calculated from the orders `A0001` and `A0002`, after which the charged amount of `A0002` changed
- **WHEN** the merge is saved
- **THEN** the merge returns the current `A0001` and `A0002`, no merged order exists, and both sources keep their status

#### Scenario: A rejected save with a new photo

- **GIVEN** an order with one stored photo, an outdated base and a staged photo file
- **WHEN** the order is saved with the staged photo
- **THEN** the save returns a conflict, the stored photo is unchanged, and the staged file still exists

### Requirement: A status update changes one field inside its transaction

Updating the status or the receipt status of orders SHALL read each order inside the transaction, SHALL change only that field, SHALL skip identifiers that no longer exist, and SHALL return the orders as stored. The caller SHALL pass the status that it saw for every order. When an order is stored as merged and the caller saw another status, the operation SHALL write nothing for the whole batch and SHALL return a conflict that carries the current orders. When the caller saw merged, the status MAY be changed. Setting the status merged SHALL be refused, because only a merge produces it.

#### Scenario: Status and receipt status change at the same time

- **WHEN** the status and the receipt status of the same order are changed before either write has returned
- **THEN** the stored order carries both changes

#### Scenario: An update after another field changed

- **GIVEN** an order whose notes changed after the caller read it
- **WHEN** the caller sets its status to purchased
- **THEN** the stored order has the status purchased and the changed notes

#### Scenario: One order of a batch has been merged

- **GIVEN** the orders `A0001` and `A0002`, which the caller saw as confirmed, after which `A0002` was merged into another order
- **WHEN** the caller sets both to purchased
- **THEN** the update returns a conflict that carries `A0002` as merged, and both orders keep their stored status

#### Scenario: Changing an order that is shown as merged

- **GIVEN** an order that is stored as merged and that the caller saw as merged
- **WHEN** the caller sets its status to purchased
- **THEN** the order is stored as purchased

#### Scenario: Setting the status merged

- **WHEN** a status update asks for the status merged
- **THEN** it is refused and no order changes

### Requirement: Every change of the ledger content advances one change sequence

The shared database SHALL provide one change sequence that only increases and that says nothing about what changed. It SHALL advance after a ledger write has changed the database and has been handed to the write-back, after the ledger was imported or cleared, and after the database was opened, created, closed or moved aside. A write that changed nothing, that is, one that inserted, rewrote and deleted no row, SHALL NOT advance it, and neither SHALL statistics, migration records or cached currency metadata; rewriting a row with the same content counts as a change. Every reader of the ledger, including the TCA features during Phase 4, SHALL use this one sequence to decide whether its content is current.

#### Scenario: A write that changes the ledger

- **GIVEN** a reader that observes the change sequence
- **WHEN** a campaign is renamed
- **THEN** the sequence increases by 1, and the write-back of the rename has been queued when the reader is told

#### Scenario: A write that is rejected

- **WHEN** an order is saved with an outdated base, or a new order uses an existing identifier
- **THEN** the change sequence stays the same

#### Scenario: A write that changes nothing

- **WHEN** a fee item that does not exist is removed, or a category that already exists is added
- **THEN** the write succeeds, the change sequence stays the same, and nothing is written back

#### Scenario: Recording statistics

- **WHEN** the number of write-backs is recorded in the migration state
- **THEN** the change sequence stays the same

#### Scenario: Importing the ledger

- **WHEN** an import commits
- **THEN** the change sequence increases, and a reader that reads afterwards receives the imported orders

### Requirement: Readers of a query share one source that reads again after changes

For every ledger query that a shared store observes, the shared module SHALL provide one source. All subscribers of a source SHALL receive the result of the same read, and a subscriber that joins while others are subscribed SHALL receive the latest result immediately, except that a fetch failure from before it joined SHALL NOT be delivered to it: the source SHALL read again instead, and the subscriber SHALL receive that result. The source SHALL read again after the change sequence advanced and when a retry is requested; changes that arrive during a read SHALL lead to one further read. Each result SHALL carry the change sequence from before its read. A read that fails, also with an unexpected exception, SHALL deliver a fetch failure and SHALL NOT end the source. When the last subscriber leaves, the source SHALL stop reading and SHALL drop its result, so that the next subscriber never receives outdated content.

#### Scenario: Two subscribers

- **GIVEN** two subscribers of the order query
- **WHEN** an order is created
- **THEN** the orders are read once and both subscribers receive the new order

#### Scenario: Several changes during one read

- **GIVEN** a read of the orders in progress
- **WHEN** three orders are created before it returns
- **THEN** one further read runs, and its result contains the three orders

#### Scenario: A read fails unexpectedly

- **GIVEN** a source whose read raises an unexpected exception once
- **WHEN** a subscriber receives the failure and requests a retry
- **THEN** the source reads again and delivers the orders

#### Scenario: Joining after a failed read

- **GIVEN** a source with one subscriber whose latest read failed
- **WHEN** another subscriber joins
- **THEN** the orders are read once more, and the first result of the new subscriber is the result of that read

#### Scenario: Subscribing again later

- **GIVEN** a source whose only subscriber left, after which an order was created
- **WHEN** a new subscriber arrives
- **THEN** its first result contains the new order

## MODIFIED Requirements

### Requirement: Repository writes match the Swift services

The shared repositories SHALL provide one operation for each operation of the Swift `OrderService`, `CampaignService` and `LookupService`, with the same name, the same failure cases, the same returned content and the same resulting data, with photo parameters and photo results expressed as file paths. Orders SHALL be read by date in descending order and campaigns by open date in descending order, and records with equal dates SHALL be ordered by identifier in ascending byte order. The catalog SHALL be ordered by the injected name collator, and callers SHALL NOT need to sort any read again. Names SHALL be matched, checked for conflicts and counted by Unicode canonical equivalence in every operation, including the operations in which the Swift services compare the stored bytes in a database query, and SHALL be stored and returned unchanged. When a name matches an existing category, payment method, order source, reconciliation status or fee item, the record SHALL keep its stored form, and the references that the operation rewrites SHALL use that stored form. A campaign, which is identified by its identifier, SHALL store its name in the submitted form. The fee and payment method names in the settings submitted by an order source edit SHALL be stored in the submitted form, except that merging into an existing order source SHALL keep the settings that the existing order source already stores. A payment method added to the accepted payment methods of an order source SHALL use the stored form of that payment method. The recorded scenarios SHALL NOT contain two names that differ only in their Unicode form, because the Swift services treat them as equal in some operations and as different in others, and SHALL NOT contain an order write that is based on outdated content or on an order that does not exist, because the SwiftData implementation repeats writes that the shared database has already accepted and does not check what the caller saw. Each write operation SHALL run in one database transaction and SHALL return failures as values. The shared repositories SHALL differ from the SwiftData implementation in two cases: an order write that is based on outdated content SHALL be rejected as defined by "A whole-order save is checked against the content it was based on" and "A status update changes one field inside its transaction", and an operation that rewrites an order whose stored values cannot be parsed SHALL fail as a whole and name that order. Renaming or removing reference data SHALL update the affected orders through the shared order transformations. The currency metadata repository SHALL provide only data primitives, namely reading the last update time, replacing all records and reading all records, and SHALL NOT decide staleness or access the network. The fixture subject `repository-scenarios` SHALL record, from the Swift services running on an in-memory SwiftData store, sequences of operations with their results, including the returned content, and the final dataset snapshot, and the Kotlin repositories SHALL reproduce every recorded result and snapshot on every target.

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
