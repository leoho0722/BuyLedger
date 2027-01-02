## ADDED Requirements

### Requirement: Campaigns and lookup items are written on top of the content the caller saw

Saving or renaming a campaign, and updating a fee item, an order source or a payment method, SHALL take the content that the caller read before the change as its base, and SHALL compare that base with the stored content in the same transaction as the write. It SHALL write only when both are equal. Two dates SHALL be equal only when they are the same instant. While campaigns are still written from Swift during Phase 4, the entry point for Swift SHALL also treat dates that differ by at most one millisecond as equal and SHALL then keep the stored date. When the stored content differs, or when the record no longer exists, the operation SHALL change no row, SHALL NOT create a record, and SHALL return a conflict that carries the current record, or no record when it was deleted. A new campaign SHALL be written without a base, and SHALL be refused with a conflict when its identifier is already used. Renaming a category or a reconciliation status SHALL return a conflict in the same way when the original name no longer exists.

Renaming or removing a campaign SHALL rewrite the orders that hold the name stored in the database, and SHALL NOT use a name supplied by the caller. Removing a campaign that no longer exists SHALL succeed without changing any row. A conflict that meets the automatic closing of a campaign SHALL be skipped without a message, and the campaign SHALL be evaluated again only at the next time that `campaign-management` defines.

#### Scenario: Saving a campaign that was closed automatically

- **GIVEN** a campaign that was read as ongoing and was closed automatically afterwards
- **WHEN** the campaign is saved with new notes and the content read earlier as its base
- **THEN** the save returns a conflict that carries the closed campaign, and the stored campaign keeps its closed status and its notes

#### Scenario: Removing a campaign that was renamed

- **GIVEN** the campaign `Spring` was renamed to `Summer`, and its orders hold the name `Summer`
- **WHEN** a screen that still shows `Spring` removes the campaign
- **THEN** the campaign no longer exists, and no order holds the name `Summer`

#### Scenario: Updating a fee item that was removed

- **GIVEN** a fee item `Shipping` that was read and then removed
- **WHEN** `Shipping` is updated with the content read earlier as its base
- **THEN** the update returns a conflict without a current record, and no fee item is created

#### Scenario: Renaming a category that was renamed elsewhere

- **GIVEN** the category `Snacks` was renamed to `Food` after the caller read it
- **WHEN** the caller renames `Snacks` to `Sweets`
- **THEN** the rename returns a conflict, and the categories contain `Food` and not `Sweets`

#### Scenario: Automatic closing meets a newer change

- **WHEN** a campaign is edited after the campaign list read it and before its automatic closing is written
- **THEN** the closing writes nothing and shows no message, and the edited campaign stays ongoing until the closing is evaluated after the next launch or on the next day

#### Scenario: Saving an unchanged campaign from Swift during Phase 4

- **GIVEN** a campaign that is still written from Swift and whose open date loses one millisecond when it is converted to Swift and back
- **WHEN** the campaign is read through the Swift campaign service and saved with the read content as both the campaign and the base
- **THEN** the save succeeds, and the stored date is unchanged

## MODIFIED Requirements

### Requirement: Repository writes match the Swift services

The shared repositories SHALL provide one operation for each operation of the Swift `OrderService`, `CampaignService` and `LookupService`, with the same name, the same failure cases, the same returned content and the same resulting data, with photo parameters and photo results expressed as file paths. Orders SHALL be read by date in descending order and campaigns by open date in descending order, and records with equal dates SHALL be ordered by identifier in ascending byte order. The catalog SHALL be ordered by the injected name collator, and callers SHALL NOT need to sort any read again. Names SHALL be matched, checked for conflicts and counted by Unicode canonical equivalence in every operation, including the operations in which the Swift services compare the stored bytes in a database query, and SHALL be stored and returned unchanged. When a name matches an existing category, payment method, order source, reconciliation status or fee item, the record SHALL keep its stored form, and the references that the operation rewrites SHALL use that stored form. A campaign, which is identified by its identifier, SHALL store its name in the submitted form. The fee and payment method names in the settings submitted by an order source edit SHALL be stored in the submitted form, except that merging into an existing order source SHALL keep the settings that the existing order source already stores. A payment method added to the accepted payment methods of an order source SHALL use the stored form of that payment method. The recorded scenarios SHALL NOT contain two names that differ only in their Unicode form, because the Swift services treat them as equal in some operations and as different in others, and SHALL NOT contain a write that is based on outdated content or that changes an order, a campaign or a lookup item that does not exist, because the SwiftData implementation repeats writes that the shared database has already accepted and does not check what the caller saw. Each write operation SHALL run in one database transaction and SHALL return failures as values. The shared repositories SHALL differ from the SwiftData implementation in three cases: an order write that is based on outdated content SHALL be rejected as defined by "A whole-order save is checked against the content it was based on" and "A status update changes one field inside its transaction", a write of a campaign or a lookup item that is based on outdated content SHALL be rejected as defined by "Campaigns and lookup items are written on top of the content the caller saw", and an operation that rewrites an order whose stored values cannot be parsed SHALL fail as a whole and name that order. Renaming or removing reference data SHALL update the affected orders through the shared order transformations. The currency metadata repository SHALL provide only data primitives, namely reading the last update time, replacing all records and reading all records, and SHALL NOT decide staleness or access the network. The fixture subject `repository-scenarios` SHALL record, from the Swift services running on an in-memory SwiftData store, sequences of operations with their results, including the returned content, and the final dataset snapshot, and the Kotlin repositories SHALL reproduce every recorded result and snapshot on every target.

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
