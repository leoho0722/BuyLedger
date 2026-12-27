## MODIFIED Requirements

### Requirement: An option added from the order editor is stored before it appears

When the user adds an order source, category, payment method or reconciliation status from inside the order editor, the new value SHALL be written to storage first. The write SHALL be performed by the lookup repository of the shared data module, and its outcome SHALL reach only the editor that asked. Only after the write succeeds SHALL it appear in lookup management and in the editor's list, selected in the draft. When the write fails, the stored lookup data, the editor's list and the draft SHALL stay unchanged, and the failure SHALL be reported without closing the open editor.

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

### Requirement: Concurrent writes to the same entity are serialized through one database

Because the data tables deliberately carry no uniqueness constraint, two concurrent writes must not each observe an empty result and each insert a row. All writes SHALL be serialized through a single database instance per process. The database's write operation SHALL run each transaction body synchronously to completion on the database's actor, so that a check for an existing identifier and the insert that depends on it happen without another transaction in between. Each transaction SHALL use a fresh data context that is saved once or discarded, rather than a long-lived context shared across transactions, and the collision check SHALL therefore observe the stored state.

#### Scenario: Concurrent same-identifier writes yield one row

- **WHEN** two writes carrying the same identifier are issued concurrently
- **THEN** exactly one row exists afterwards and the later write resolves through the create-collision path rather than inserting a duplicate

##### Example: Twenty concurrent creates

- **GIVEN** an empty store
- **WHEN** 20 tasks call `OrderService.createOrder` concurrently with orders that all use identifier `order-001`
- **THEN** exactly one row with identifier `order-001` exists
- **AND** 19 of the calls throw `OrderError.identifierCollision(id: "order-001")`

#### Scenario: Database instance is reused

- **WHEN** the app creates its services and its migration service at launch
- **THEN** one database instance is created, and each of them receives that instance

#### Scenario: A transaction does not inherit another transaction's context

- **WHEN** two write transactions run one after the other
- **THEN** each receives its own data context
- **AND** the second transaction's context holds no object state left by the first

### Requirement: A failed write leaves nothing behind for later writes

When a database write fails, either inside its transaction body or when saving, none of its changes SHALL reach the store, including through any later successful write that touches the same row. A deletion that failed SHALL NOT be treated as done by a later operation, and field changes that failed SHALL NOT be persisted by a later write that changes other fields of the same row. The test suite SHALL include a guard that injects a real save failure into the failing transaction's own context, and that guard SHALL fail when transactions are changed to share a long-lived context.

#### Scenario: A later operation on the same row does not persist a failed change

- **GIVEN** a stored order and a write to that order that fails during save
- **WHEN** a later write to the same order succeeds
- **THEN** the store reflects only the later write applied to the state before the failed write

##### Example: Follow-up operations after a failed write

| Failed write | Later operation on the same order | Required stored outcome |
| ------------ | --------------------------------- | ----------------------- |
| `removeOrder` of `order-001` | `removeOrder` of `order-001` | no row with identifier `order-001` remains |
| `removeOrder` of `order-001` | `createOrder` with identifier `order-001` | the create throws `identifierCollision(id: "order-001")` and exactly one row remains |
| `removeOrder` of `order-001` | `saveOrder` of `order-001` | exactly one row with identifier `order-001` remains |
| `saveOrder` changing notes, payment method, and charged amount of `order-001` | `CampaignService.renameCampaign` renaming a campaign that `order-001` belongs to | the row keeps its notes, payment method, and charged amount from before the failed save and carries the new campaign name |

#### Scenario: Reintroducing a shared context is caught

- **WHEN** the database is changed so that write transactions reuse one long-lived context
- **THEN** at least one follow-up scenario in the guard fails



---
