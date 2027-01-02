## MODIFIED Requirements

### Requirement: Orders reference reference data by name

Orders SHALL reference categories, payment methods, order sources, reconciliation statuses, campaigns and fee items by name, without foreign keys to those tables, so that an order referring to a name that no longer exists is stored as it is. The child rows of an order SHALL reference the order through a foreign key with cascading deletion. Order identifiers, campaign identifiers, and the names of categories, payment methods, order sources, reconciliation statuses and fee items SHALL be unique by exact comparison, which is stricter than SwiftData V19, where no uniqueness is declared; campaigns SHALL be identified by their identifier, and the database SHALL NOT enforce unique campaign names, because campaigns that shared a name before the uniqueness rule of `campaign-management` SHALL remain readable and editable. Rejecting a new duplicate campaign name SHALL stay with the caller that saves the campaign.

#### Scenario: An order refers to a missing category

- **GIVEN** no category named `Item 9` exists
- **WHEN** an order with the category `Item 9` is saved
- **THEN** the save succeeds and the order reads back with the category `Item 9`

#### Scenario: Removing an order

- **WHEN** an order with items, fee entries and photos is removed
- **THEN** none of its child rows remain

### Requirement: Repository writes match the Swift services

The shared repositories SHALL provide one operation for each operation of the Swift `OrderService`, `CampaignService` and `LookupService`, with the same name, the same failure cases, the same returned content and the same resulting data, with photo parameters and photo results expressed as file paths. Orders SHALL be read by date in descending order and campaigns by open date in descending order, and records with equal dates SHALL be ordered by identifier in ascending byte order. The catalog SHALL be ordered by the injected name collator, and callers SHALL NOT need to sort any read again. Names SHALL be matched, checked for conflicts and counted by Unicode canonical equivalence in every operation, including the operations in which the Swift services compare the stored bytes in a database query, and SHALL be stored and returned unchanged. When a name matches an existing category, payment method, order source, reconciliation status or fee item, the record SHALL keep its stored form, and the references that the operation rewrites SHALL use that stored form. A campaign, which is identified by its identifier, SHALL store its name in the submitted form. The fee and payment method names in the settings submitted by an order source edit SHALL be stored in the submitted form, except that merging into an existing order source SHALL keep the settings that the existing order source already stores. A payment method added to the accepted payment methods of an order source SHALL use the stored form of that payment method. The recorded scenarios SHALL NOT contain two names that differ only in their Unicode form, because the Swift services treat them as equal in some operations and as different in others. Each write operation SHALL run in one database transaction and SHALL return failures as values. The shared repositories SHALL differ from the Swift services in two cases that the app does not reach: a batch that contains the same new order identifier more than once SHALL store one order with the content and the photos of the last entry, and an operation that rewrites an order whose stored values cannot be parsed SHALL fail as a whole and name that order. Renaming or removing reference data SHALL update the affected orders through the shared order transformations. The currency metadata repository SHALL provide only data primitives, namely reading the last update time, replacing all records and reading all records, and SHALL NOT decide staleness or access the network. The fixture subject `repository-scenarios` SHALL record, from the Swift services running on an in-memory SwiftData store, sequences of operations with their results, including the returned content, and the final dataset snapshot, and the Kotlin repositories SHALL reproduce every recorded result and snapshot on every target.

#### Scenario: Creating an order with an existing identifier

- **GIVEN** an order with identifier `A0001` exists
- **WHEN** another order with identifier `A0001` is created
- **THEN** the repository returns the identifier collision failure for `A0001` and the stored orders are unchanged, as in the recorded Swift scenario

#### Scenario: Saving an order whose identifier does not exist

- **GIVEN** no order with identifier `A0009` exists
- **WHEN** an order `A0009` with one photo is saved through the single-order save operation
- **THEN** the order and its photo are inserted, as in the recorded Swift scenario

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

#### Scenario: A batch repeats a new identifier

- **GIVEN** no order with identifier `A0001` exists
- **WHEN** two orders with identifier `A0001` are saved in one batch
- **THEN** one order `A0001` exists with the content and the photos of the second entry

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
