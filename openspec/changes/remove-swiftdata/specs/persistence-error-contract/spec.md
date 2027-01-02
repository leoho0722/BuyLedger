## MODIFIED Requirements

### Requirement: Persistence storage failures use a shared typed error

The Swift code that reads and writes the currency cache of the shared database SHALL report failures with PersistenceError, an Error and Sendable enum with the cases fetchFailed and saveFailed. PersistenceError SHALL NOT conform to Equatable. Each case SHALL carry the failure under an underlying label whose type is constrained to Error and Sendable, rather than only its localized description. Callers that need to distinguish cases SHALL pattern-match the case rather than compare whole values.

#### Scenario: A read failure is classified as a fetch failure

- **WHEN** the shared database cannot return the cached currency codes
- **THEN** the operation throws PersistenceError.fetchFailed carrying the failure that the shared database reported

#### Scenario: A write failure is classified as a save failure

- **GIVEN** a cache with TWD and USD
- **WHEN** the shared database rejects a replacement with JPY
- **THEN** the operation throws PersistenceError.saveFailed carrying the failure that the shared database reported, and the cache still contains TWD and USD

---
### Requirement: Domain persistence errors preserve semantic failures

A ledger write SHALL report a business rule that rejects it as an outcome of the operation, and SHALL report a storage failure as a failure of the operation, so that a caller never reads one as the other. Both SHALL be returned as values. `OrderRepository.createOrder` and `OrderRepository.mergeOrders` SHALL report an existing order identifier as an identifier collision that names the identifier. An order save that is based on outdated content SHALL report a conflict that carries the current order and its photos, or no order when the order was deleted. A status update SHALL report a conflict that carries the current orders when an order was merged in the meantime, and a merge SHALL report the current content of its sources when a source order changed or was deleted.

A storage failure SHALL end the transaction without a stored change, SHALL carry the original error, or the entity, the identifier and the field when a stored value cannot be parsed, and SHALL NOT advance the change sequence. An operation without a business rule that can reject it SHALL return only success or a storage failure.

#### Scenario: Duplicate order creation remains a semantic error

- **GIVEN** an order with identifier `order-001` already exists
- **WHEN** `OrderRepository.createOrder` receives another order with identifier `order-001`
- **THEN** the operation succeeds with the outcome identifier collision for `order-001`
- **AND** the existing order is not overwritten

#### Scenario: A domain write exposes a mapped storage failure

- **WHEN** the storage fails during an order write
- **THEN** the operation returns a save failure that carries the original error, and no outcome of a business rule
- **AND** neither the order nor any photo of that write reaches the store

##### Example: Order save failure

- **GIVEN** a stored order with one photo, and an edit with other notes and two staged photos of which one no longer exists
- **WHEN** `OrderRepository.saveOrderPersistingPhotos` saves the edit
- **THEN** it returns a save failure
- **AND** a later fetch returns the order with its original notes and its original photo, and the staged photo that exists is still in the staging directory

#### Scenario: A save conflict remains a semantic error

- **GIVEN** an order with identifier `order-001` that was changed after the caller read it
- **WHEN** `OrderRepository.saveOrder` receives new content with the content read earlier as its base
- **THEN** the operation succeeds with the outcome conflict, which carries the stored order and its photos
- **AND** the stored order is unchanged

#### Scenario: A save of a deleted order remains a semantic error

- **GIVEN** an order with identifier `order-001` that was deleted after the caller read it
- **WHEN** `OrderRepository.saveOrder` receives new content with the content read earlier as its base
- **THEN** the operation succeeds with the outcome conflict, which carries no current order
- **AND** no order with identifier `order-001` exists

---
### Requirement: Persistence boundaries use complete typed throws contracts

Every Swift service operation that reads or writes stored data and can throw SHALL declare a concrete typed throws contract that includes every error it can emit. Errors of the shared modules and of Foundation SHALL NOT escape as the thrown error type; a source error carried under an underlying label is not an escape, because the caller still receives the declared typed error. An operation that only uses the currency cache SHALL expose PersistenceError, and a service that combines API and persistence operations SHALL use a concrete wrapper for the complete union.

#### Scenario: A persistence-only operation exposes the persistence error type

- **WHEN** a caller reads the currency cache
- **THEN** the operation signature is `throws(PersistenceError)`

#### Scenario: A combined service exposes its complete error union

- **WHEN** a caller invokes CurrencyMetadataService.refreshIfStale
- **THEN** the operation signature exposes CurrencyMetadataServiceError
- **AND** the caller can distinguish API and persistence cases without inspecting an untyped error

##### Example: Distinguishing API and cache failures

- **GIVEN** the API can throw `.api` and the cache can throw `.persistence`
- **WHEN** the caller invokes `refreshIfStale`
- **THEN** the caller can pattern-match both cases on `CurrencyMetadataServiceError`

## REMOVED Requirements

### Requirement: Store quarantine uses a separate typed recovery error

**Reason**: The quarantine only moves SwiftData files, which no longer exist.
**Migration**: Moving the ledger aside is defined by `persistence-failure-recovery` "A ledger is moved aside only after confirmation and is kept"; its result is a value of the shared module.

---
### Requirement: Typed error conversion preserves existing data safety behavior

**Reason**: It protects the SwiftData transactions, which are removed.
**Migration**: A failed write of the shared database leaves no change, as "Domain persistence errors preserve semantic failures" and "Persistence storage failures use a shared typed error" require.

---
### Requirement: Unparsable stored raw values fail the read

**Reason**: It describes the SwiftData records, which are removed.
**Migration**: The shared database reports unknown stored values as defined by `shared-ledger-database` "The shared database represents every ledger record without loss".
