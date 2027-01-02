## MODIFIED Requirements

### Requirement: Concurrent writes to the same entity are serialized through one database

Two concurrent writes must not each observe that an identifier is free and each insert a row. All ledger writes SHALL be serialized through a single shared database per process: one write commits before the next one starts, so that a check for an existing identifier and the insert that depends on it happen without another write in between, and the collision check observes the stored state. The SwiftData store SHALL likewise be used through a single database instance per process, whose write operation runs each transaction body synchronously to completion on the database's actor. Each of its transactions SHALL use a fresh data context that is saved once or discarded, rather than a long-lived context shared across transactions.

#### Scenario: Concurrent same-identifier writes yield one row

- **WHEN** two writes carrying the same identifier are issued concurrently
- **THEN** exactly one row exists afterwards and the later write resolves through the create-collision path rather than inserting a duplicate

##### Example: Twenty concurrent creates

- **GIVEN** an empty store
- **WHEN** 20 callers call `OrderRepository.createOrder` concurrently with orders that all use identifier `order-001`
- **THEN** exactly one row with identifier `order-001` exists
- **AND** 19 of the calls return the identifier collision for `order-001`

#### Scenario: Database instance is reused

- **WHEN** the app creates its migration service and opens the SwiftData store for a pending import
- **THEN** one database instance is created, and the import, the comparison and the recovery receive that instance

#### Scenario: A transaction does not inherit another transaction's context

- **WHEN** two write transactions run one after the other
- **THEN** each receives its own data context
- **AND** the second transaction's context holds no object state left by the first

### Requirement: An option added from the order editor is stored before it appears

When the user adds an order source, category, payment method or reconciliation status from inside the order editor, the new value SHALL be written to storage first. The write SHALL be performed by the lookup repository of the shared data module, and its outcome SHALL reach only the editor that asked. Only after the write succeeds SHALL it appear in lookup management and in the editor's list, selected in the draft unless the user has gone back from the add form in the meantime. When the write fails, the stored lookup data, the editor's list and the draft SHALL stay unchanged, and the failure SHALL be reported without closing the open editor.

Going back from the add form while the value is being written SHALL NOT cancel the write. The value SHALL then appear in the editor's list without being selected, because the user may have chosen another option since, and a failure SHALL be reported by the order editor. Until the write ends, the editor SHALL NOT be saved or closed and no further option can be added from it, and the controls for these actions SHALL be disabled.

#### Scenario: A stored category appears and is selected

- **WHEN** the user adds the category 香氛 from the order editor and the write succeeds
- **THEN** 香氛 appears in the editor's category list and in lookup management, and the draft has 香氛 selected

#### Scenario: A failed add leaves everything unchanged

- **GIVEN** writing a new category fails
- **WHEN** the user adds the category 香氛 from the order editor
- **THEN** 香氛 does not appear in the editor's list or in lookup management, the draft keeps its previous categories, the editor stays open, and the editor reports that the option was not added

#### Scenario: A write that finishes after its editor closed changes no other editor

- **GIVEN** the user adds the category 香氛 from order editor A, the window of A closes before the write finishes, and order editor B is open in another window
- **WHEN** the write succeeds and B reads the lookups again
- **THEN** 香氛 is stored and offered by editor B, and editor B's draft and selected categories are unchanged

#### Scenario: A new payment method keeps its flags

- **WHEN** the user adds the payment method 街口支付 marked as cardless from the order editor and the write succeeds
- **THEN** the stored payment method, lookup management and the editor's list all carry the cardless flag for 街口支付

#### Scenario: Leaving the add form does not cancel the write

- **GIVEN** the user submitted the category 香氛 in the add form of the order editor and the write has not finished
- **WHEN** the user goes back to the picker and the write succeeds
- **THEN** 香氛 is stored and offered by the picker, the picker stays open, and the draft keeps its previous categories

#### Scenario: A write that fails after leaving the add form is reported

- **GIVEN** the user submitted the category 香氛 in the add form of the order editor and the write has not finished
- **WHEN** the user goes back to the picker and the write fails
- **THEN** the order editor reports that the option was not added, the list and the draft stay unchanged, and the editor can be used after the report is dismissed
