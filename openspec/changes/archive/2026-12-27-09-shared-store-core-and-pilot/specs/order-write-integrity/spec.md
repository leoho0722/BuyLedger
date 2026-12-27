## MODIFIED Requirements

### Requirement: Writes declare create or update intent, and create never overwrites

The persistence layer SHALL distinguish a create intent from an update intent. A create intent that encounters an existing row with the same identifier SHALL fail and SHALL NOT modify the existing row. Only an update intent SHALL replace an existing row, and only when the stored row still equals the content that the caller read. An update intent for an order that does not exist SHALL fail and SHALL NOT insert it. Silent overwrite on identifier collision SHALL NOT be possible.

#### Scenario: Create intent refuses to overwrite

- **WHEN** a create intent is issued for an order whose identifier already exists
- **THEN** the operation fails with a distinguishable error and every field of the existing row is unchanged

#### Scenario: Update intent still replaces

- **WHEN** an update intent is issued for an existing order whose stored content equals the content that the caller read
- **THEN** the existing row is replaced with the supplied values

#### Scenario: Update intent does not insert

- **WHEN** an update intent is issued for an order whose identifier is not present
- **THEN** the operation fails with a distinguishable error and no order is inserted

#### Scenario: Create intent inserts when there is no collision

- **WHEN** a create intent is issued for an order whose identifier is not present
- **THEN** the order is inserted
