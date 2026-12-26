## MODIFIED Requirements

### Requirement: Lookup data has a single source shared by every consumer

The five lookup kinds — order source together with its fee and accepted payment method configuration, category, payment method, reconciliation status, and fee item — SHALL have the shared database as their one source, rather than being maintained as copies by each feature that reads them. A consumer SHALL derive its view of a lookup kind from the latest read of that source, and SHALL read it again after every committed change of the ledger.

Only the lookup repository of the shared data module SHALL write lookup data. The management stores SHALL use it for every operation, and the order editor's store SHALL use only its operations that add an option. A screen that offers lookup values SHALL read the five kinds in one storage read. Within that read, a kind whose read fails SHALL keep the values the screen already has while the other kinds are replaced, and the orders SHALL still be shown. No screen SHALL hand its copy of the lookup values to another screen.

A lookup write SHALL change the lookup item, every order source configuration that refers to it, and every order that refers to it in one transaction, so that a change of one kind that alters another kind's configuration (such as deleting a payment method an order source accepts) reaches every consumer with the same read. When any part of the write fails, the whole write SHALL fail and leave the database unchanged.

Consistency SHALL NOT depend on hand-written synchronization between copies. A management screen SHALL NOT tell other features which names or orders its write changed; the consumers that hold orders or the catalog in memory SHALL read them again as defined by the `shared-ledger-database` requirement "Every change of the ledger content advances one change sequence", so that a derived list that unions lookup values with values used by orders does not contain the old name once that read has been applied.

#### Scenario: Renaming reaches every consumer once the write succeeds

- **WHEN** a lookup item of any kind is renamed and the write succeeds
- **THEN** the management list, the order editor's selectable values for that kind and the orders that referenced the old value show the new name once each of them has applied the read that follows the write

##### Example: renaming a reconciliation status

- **GIVEN** the reconciliation statuses are ["待對帳"] and the stored order A1 has the reconciliation status "待對帳"
- **WHEN** the user renames "待對帳" to "對帳中" on the management screen and the write succeeds
- **THEN** the stored order A1 has the reconciliation status "對帳中", and after the read that follows the write the management list shows ["對帳中"]

#### Scenario: A rename never leaves the old name reachable

- **WHEN** a lookup item is renamed and a selectable list unions lookup values with values already used by orders
- **THEN** that list does not contain the old name once the read that follows the write has been applied

#### Scenario: A failed rename rewrites no orders

- **WHEN** the database rejects a rename
- **THEN** the stored orders and the in-memory orders still reference the old name, and no consumer reads the ledger again because of it

#### Scenario: Adding inside the order editor is visible in management

- **WHEN** the user adds a lookup item from within the order editor
- **THEN** the item appears on that kind's management screen without relaunching the app

#### Scenario: Lookup values are available without visiting their management screens

- **GIVEN** the stored categories are ["服飾", "美妝"]
- **WHEN** the app launches and the user opens a new order editor as soon as the orders have loaded, without visiting the categories management screen
- **THEN** the editor's category list contains 服飾 and 美妝

#### Scenario: One kind fails to read

- **WHEN** a screen that already shows categories and reconciliation statuses reads the lookups again, and only the reconciliation statuses fail
- **THEN** the screen shows the categories of the new read, keeps the reconciliation statuses it had, and still shows the orders

#### Scenario: Deleting removes the value from every consumer

- **WHEN** a lookup item is deleted and the write succeeds
- **THEN** the order editor no longer offers it as a selectable value

### Requirement: Adding a lookup kind is a compile-time obligation

The lookup-kind type SHALL cover the kinds that orders reference by name: order source, category, payment method, and reconciliation status. The differences between these kinds — how an order references a value of that kind, and how an order is rewritten when that value is renamed — SHALL be expressed on the lookup-kind type itself as exhaustive mappings, so that introducing a new kind fails to compile until those differences are supplied. Fee items SHALL NOT be a case of the lookup-kind type, because their rename and merge rewrite fee entries by a combination rule rather than by replacing a name.

Consumers SHALL NOT branch on lookup kind to perform these operations; they SHALL delegate to the kind. Introducing a new kind SHALL NOT require the app coordinator to hold lookup values or to pass on a lookup write.

Which table each lookup kind reads and writes SHALL be dispatched in one place inside the shared data module, as an exhaustive mapping over the kinds, so that a management store does not repeat a branch over the kinds for each operation. The shared management store SHALL accept only the kinds it manages, category and reconciliation status, so that it cannot be created for a kind that has its own management store. Renaming through that dispatch SHALL likewise cover only category and reconciliation status: order sources and payment methods SHALL be renamed only through the writes of their own editors, so that no entry point renames them without carrying their configuration.

#### Scenario: A new kind does not compile until its differences are supplied

- **WHEN** a new lookup kind is added to the lookup-kind type
- **THEN** compilation fails until that kind supplies how orders reference it, how orders are rewritten on rename, and which table it reads and writes

#### Scenario: Cascade contains no per-kind branching at the call site

- **WHEN** the cascade that rewrites orders after a rename is inspected
- **THEN** it delegates to the lookup kind and contains no branch over the set of kinds

### Requirement: Payment method classification lookup tolerates duplicate names

The payment method classification shown on the management screen and used to pre-fill the payment method editor SHALL be read through a single lookup by name over the payment methods that were read. The lookup SHALL NOT assume that payment method names are unique, because data imported from an earlier version can contain duplicates; when several entries share a name, it SHALL use the first entry in the stored order. A name with no entry SHALL read as having no classification flags set.

#### Scenario: Duplicate payment method names do not terminate the screen

- **WHEN** the stored payment methods contain two entries with the same name
- **THEN** the management screen lists the payment methods and shows the classification badges of the first entry for that name, without terminating

##### Example: classification lookup by name

| Stored entries (in order) | Looked-up name | Flags read |
| ------------------------- | -------------- | ---------- |
| 匯款 (bank transfer), 匯款 (cardless) | 匯款 | bank transfer only |
| 信用卡 (none) | 信用卡 | none |
| 信用卡 (none) | 貨到付款 | none |
