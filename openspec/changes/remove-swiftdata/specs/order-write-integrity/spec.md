## MODIFIED Requirements

### Requirement: Writes declare create or update intent, and create never overwrites

The shared ledger database SHALL distinguish a create intent from an update intent. A create intent that encounters an existing row with the same identifier SHALL fail and SHALL NOT modify the existing row. Only an update intent SHALL replace an existing row, and only when the stored row still equals the content that the caller read. An update intent for an order that does not exist SHALL fail and SHALL NOT insert it. Silent overwrite on identifier collision SHALL NOT be possible.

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

---
### Requirement: Concurrent writes to the same entity are serialized through one database

Two concurrent writes must not each observe that an identifier is free and each insert a row. All ledger writes SHALL be serialized through a single shared database per process: one write commits before the next one starts, so that a check for an existing identifier and the insert that depends on it happen without another write in between, and the collision check observes the stored state.

#### Scenario: Concurrent same-identifier writes yield one row

- **WHEN** two writes carrying the same identifier are issued concurrently
- **THEN** exactly one row exists afterwards and the later write resolves through the create-collision path rather than inserting a duplicate

##### Example: Twenty concurrent creates

- **GIVEN** an empty store
- **WHEN** 20 callers call `OrderRepository.createOrder` concurrently with orders that all use identifier `order-001`
- **THEN** exactly one row with identifier `order-001` exists
- **AND** 19 of the calls return the identifier collision for `order-001`

#### Scenario: Database instance is reused

- **WHEN** the launch preparation opens the ledger and the shared stores are created afterwards
- **THEN** every repository uses the one database handle of the process
