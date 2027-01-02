# persistence-error-contract Specification

## Purpose

Define typed error contracts for SwiftData persistence, repository boundaries, and store recovery.

## Requirements

### Requirement: Persistence storage failures use a shared typed error

The persistence layer SHALL expose PersistenceError as an Error and Sendable enum with fetchFailed, saveFailed, and containerCreationFailed cases. PersistenceError SHALL NOT conform to Equatable. Each case that wraps a failure SHALL carry that failure under an underlying label whose type is constrained to Error and Sendable, rather than only its localized description. A framework error SHALL be bridged to NSError when it is wrapped, so that its domain, code, and user info survive the boundary. An error type the application itself defines SHALL be carried without bridging, so that a caller can pattern-match its fields. SwiftData fetch failures inside a database read or write SHALL map to fetchFailed, save failures SHALL map to saveFailed, and ModelContainer creation failures SHALL map to containerCreationFailed. Callers that need to distinguish cases SHALL pattern-match the case rather than compare whole values.

#### Scenario: A fetch failure is classified as a fetch failure

- **WHEN** a database transaction cannot complete a SwiftData fetch
- **THEN** the operation throws PersistenceError.fetchFailed carrying the bridged source error

##### Example: Fetching an unreadable store

- **GIVEN** the database read reports a fetch failure carrying an underlying error
- **WHEN** `LegacyOrderReader.fetchOrders` performs the fetch inside a database read
- **THEN** it throws `PersistenceError.fetchFailed(underlying:)` whose underlying error has the same domain, code, and localized description as the reported error

#### Scenario: A save failure is classified as a save failure

- **WHEN** the database cannot complete the save at the end of a write transaction
- **THEN** the write throws the caller's error type wrapping PersistenceError.saveFailed carrying the bridged source error

##### Example: Saving a currency cache that SwiftData rejects

- **GIVEN** SwiftData rejects the save because a relationship exceeds its maximum count
- **WHEN** `SwiftDataCurrencyCache.replaceAll` replaces the cached codes
- **THEN** it throws `PersistenceError.saveFailed(underlying:)` whose underlying error has the same domain and code as the error SwiftData reported

#### Scenario: A container creation failure is classified as a container failure

- **WHEN** PersistenceContainer cannot create a ModelContainer
- **THEN** the container factory maps the source error to PersistenceError.containerCreationFailed carrying the bridged error

##### Example: Store parent path is a file

- **GIVEN** ModelContainer creation fails because the store's parent path is an existing file
- **WHEN** the persistence container factory creates a container
- **THEN** the operation maps it to `PersistenceError.containerCreationFailed(underlying:)` whose underlying error has the same domain and code as the reported error

#### Scenario: The original failure survives the boundary

- **WHEN** a caller inspects a thrown PersistenceError for diagnostics
- **THEN** the underlying value reports the domain, code, and user info of the failure the framework raised, not a message string reconstructed from it

---
### Requirement: Domain persistence errors preserve semantic failures

A ledger write SHALL report a business rule that rejects it as an outcome of the operation, and SHALL report a storage failure as a failure of the operation, so that a caller never reads one as the other. Both SHALL be returned as values. `OrderRepository.createOrder` and `OrderRepository.mergeOrders` SHALL report an existing order identifier as an identifier collision that names the identifier. An order save that is based on outdated content SHALL report a conflict that carries the current order and its photos, or no order when the order was deleted. A status update SHALL report a conflict that carries the current orders when an order was merged in the meantime, and a merge SHALL report the current content of its sources when a source order changed or was deleted.

A storage failure SHALL end the transaction without a stored change, SHALL carry the original error, or the entity, the identifier and the field when a stored value cannot be parsed, and SHALL NOT advance the change sequence. An operation without a business rule that can reject it SHALL return only success or a storage failure.

The SwiftData code that remains has no semantic failure of its own: the readers and the currency cache SHALL throw the shared PersistenceError directly rather than a feature-named wrapper.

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
### Requirement: Currency metadata preserves cache and API error categories

CurrencyMetadataService SHALL read and write the currency cache of the shared database. It SHALL throw CurrencyMetadataServiceError.persistence(.emptyCodeList) when a refresh receives an empty code list and SHALL leave existing cached codes unchanged. Other cache fetch and save failures SHALL use CurrencyMetadataPersistenceError.storage(PersistenceError). CurrencyMetadataService SHALL use CurrencyMetadataServiceError to distinguish api(APIError) from persistence(CurrencyMetadataPersistenceError). Neither error type SHALL conform to Equatable.

#### Scenario: An empty code list does not clear an existing cache

- **GIVEN** the cache contains TWD and USD and is older than the refresh interval
- **WHEN** CurrencyMetadataService.refreshIfStale receives an empty code list from the backend
- **THEN** the service throws CurrencyMetadataServiceError.persistence(.emptyCodeList)
- **AND** the cache still contains TWD and USD

#### Scenario: An API failure is not classified as persistence failure

- **WHEN** CurrencyMetadataService cannot fetch supported codes because the HTTP client throws a transport failure
- **THEN** the service throws CurrencyMetadataServiceError.api carrying that transport failure

#### Scenario: A cache failure is not classified as an API failure

- **WHEN** CurrencyMetadataService cannot read or write the currency cache of the shared database
- **THEN** the service throws CurrencyMetadataServiceError.persistence with the corresponding CurrencyMetadataPersistenceError

##### Example: Cache save failure

- **GIVEN** the cache contains TWD and USD and is stale, and the shared database rejects the new currency codes
- **WHEN** `CurrencyMetadataService.refreshIfStale` writes the fetched codes
- **THEN** it throws `CurrencyMetadataServiceError.persistence(.storage(.saveFailed(underlying:)))` whose underlying error is the failure that the shared database reported
- **AND** the cache still contains TWD and USD

---
### Requirement: Persistence boundaries use complete typed throws contracts

Every throwing database operation (including the database's store quarantine operation), PersistenceContainer throwing helper, and service closure SHALL declare a concrete typed throws contract that includes every error the boundary can emit. Raw SwiftData and Foundation errors SHALL NOT escape those boundaries as the thrown error type; a wrapped source error carried under an underlying label is not an escape, because the caller still receives the declared typed error. Service closures that only use one persistence domain SHALL use the corresponding concrete typed error; a service that combines API and persistence operations SHALL use a concrete wrapper for the complete union. The database write operation SHALL be generic over a failure type that can wrap PersistenceError, so that the caller's typed error is preserved through the transaction.

#### Scenario: A persistence-only service exposes the persistence error type

- **WHEN** a caller invokes a reader operation that only performs database transactions
- **THEN** the operation signature exposes PersistenceError
- **AND** the operation does not expose any Error

##### Example: Fetching orders from SwiftData

- **GIVEN** the database read inside `LegacyOrderReader.fetchOrders` throws `PersistenceError.fetchFailed(underlying:)`
- **WHEN** a caller invokes `LegacyOrderReader.fetchOrders`
- **THEN** its typed signature remains `throws(PersistenceError)`

#### Scenario: A combined service exposes its complete error union

- **WHEN** a caller invokes CurrencyMetadataService.refreshIfStale
- **THEN** the operation signature exposes CurrencyMetadataServiceError
- **AND** the caller can distinguish API and persistence cases without inspecting an untyped error

##### Example: Distinguishing API and cache failures

- **GIVEN** the API can throw `.api` and the cache can throw `.persistence`
- **WHEN** the caller invokes `refreshIfStale`
- **THEN** the caller can pattern-match both cases on `CurrencyMetadataServiceError`

#### Scenario: Raw framework errors stop at the persistence boundary

- **WHEN** SwiftData or Foundation throws an error inside a persistence operation
- **THEN** the public operation throws one of its declared typed error cases
- **AND** the raw framework error reaches the caller only as the bridged underlying value of that typed case

##### Example: Foundation save error

- **GIVEN** Foundation reports a permission-denied error while writing a store file
- **WHEN** the quarantine operation handles the failure
- **THEN** it throws `PersistenceRecoveryError.fileMoveFailed` with the file name and that bridged error

---
### Requirement: Store quarantine uses a separate typed recovery error

The database's store quarantine operation SHALL use PersistenceRecoveryError with directoryResolutionFailed, directoryCreationFailed, and fileMoveFailed(fileName:) cases, each carrying the bridged source error under an underlying label whose type is constrained to Error and Sendable. PersistenceRecoveryError SHALL NOT conform to Equatable. The operation SHALL return nil and SHALL NOT create a recovery directory when no known store file exists. The database's quarantine operation SHALL perform the move for the production store location and SHALL return nil without touching the file system for an in-memory database. PersistenceRecoveryError SHALL keep conforming to LocalizedError because its description is shown in the persistence failure screen, and that description SHALL be the localized description of the source error, preceded by the file name when a store file could not be moved.

#### Scenario: No store files require no recovery directory

- **GIVEN** a database whose store location is a directory that contains none of the known store files
- **WHEN** the database's quarantine operation runs
- **THEN** the operation returns nil
- **AND** no recovery directory is created inside that directory

#### Scenario: A file move failure identifies the file

- **WHEN** moving a known store file fails
- **THEN** the operation throws PersistenceRecoveryError.fileMoveFailed with that file name and the bridged source error

##### Example: Store sidecar cannot move

- **GIVEN** `BuyLedger.store-wal` cannot be moved and reports a permission-denied error
- **WHEN** quarantine processes the sidecar
- **THEN** it throws `PersistenceRecoveryError.fileMoveFailed(fileName: "BuyLedger.store-wal", underlying:)` whose underlying error has the same domain and code as the reported error

#### Scenario: Application Support resolution failure is classified as recovery failure

- **WHEN** the production database's quarantine operation cannot resolve the Application Support directory
- **THEN** it throws PersistenceRecoveryError.directoryResolutionFailed carrying the bridged source error

##### Example: Application Support lookup fails

- **GIVEN** FileManager reports a no-such-file error
- **WHEN** the production database resolves Application Support for quarantine
- **THEN** it throws `PersistenceRecoveryError.directoryResolutionFailed(underlying:)` whose underlying error has the same domain and code as the reported error

#### Scenario: An in-memory database has nothing to quarantine

- **WHEN** the quarantine operation runs on a database backed by an in-memory container
- **THEN** it returns nil
- **AND** no directory is resolved, created, or moved

#### Scenario: The failure screen still shows a readable reason

- **WHEN** the persistence failure screen reports a recovery failure
- **THEN** the shown text is the localized description of the source error, and it starts with the file name when a store file could not be moved




---
### Requirement: Typed error conversion preserves existing data safety behavior

Typed error conversion SHALL preserve successful persistence behavior, existing semantic error behavior, cache protection, and transaction discard behavior. The conversion SHALL NOT change schema, migration, store location, ordering, replacement semantics, deletion semantics, or seed semantics.

#### Scenario: A failed transactional write leaves no pending mutation

- **WHEN** a database write fails inside its transaction body or during save
- **THEN** the transaction's context is discarded before the typed error is thrown
- **AND** a later fetch does not observe the failed pending mutation
- **AND** a later write to the same entity does not persist the failed mutation

##### Example: Replacing the currency cache is discarded

- **GIVEN** a stored currency cache with TWD and USD, and a replacement with JPY whose save SwiftData rejects because a relationship exceeds its maximum count
- **WHEN** `SwiftDataCurrencyCache.replaceAll` fails
- **THEN** the typed storage error is thrown after the transaction's context is discarded
- **AND** a later fetch sees TWD and USD with their original update time

#### Scenario: Successful persistence behavior remains unchanged

- **WHEN** a persistence operation succeeds
- **THEN** it returns the same values and applies the same data changes as before the error contract change
- **AND** no schema or migration behavior changes

##### Example: Successful replacement of the currency cache

- **GIVEN** a stored currency cache
- **WHEN** `SwiftDataCurrencyCache.replaceAll` succeeds with other codes and a later update time
- **THEN** a later fetch returns exactly the new codes and that update time

---
### Requirement: Unparsable stored raw values fail the read

A persistence record SHALL NOT substitute a default domain value when a stored raw value does not match any known case. When OrderRecord cannot resolve its stored payment receipt status, or CampaignRecord cannot resolve its stored campaign status, the conversion SHALL throw PersistenceError.fetchFailed and the enclosing read SHALL fail with that error.

The thrown error SHALL carry a dedicated record decoding error as its underlying value. That decoding error SHALL conform to Error and Sendable and SHALL carry four string values: the record type name, the identifier of the record that failed, the field name whose raw value could not be resolved, and the unresolved raw value itself. Because the application defines it, it SHALL be carried as the underlying value without being bridged to NSError, so that a caller can read those four values directly. PersistenceError SHALL NOT gain a new case for this failure.

#### Scenario: An unknown payment receipt status fails the read

- **GIVEN** a stored order row whose payment receipt status raw value matches no known case
- **WHEN** a caller fetches orders
- **THEN** the fetch throws PersistenceError.fetchFailed whose underlying value is the record decoding error
- **AND** that decoding error names the order record type, the identifier of that order, the payment receipt status field, and the unresolved raw value
- **AND** no order is returned with a substituted pending status

##### Example: Order row with a retired status string

- **GIVEN** an order row with identifier `order-001` stores `"legacy-status"` as its payment receipt status
- **WHEN** `LegacyOrderReader.fetchOrders` performs the fetch
- **THEN** it throws `PersistenceError.fetchFailed` whose underlying decoding error carries record type `"OrderRecord"`, identifier `"order-001"`, field `"paymentReceiptStatus"`, and raw value `"legacy-status"`

#### Scenario: An unknown campaign status fails the read

- **GIVEN** a stored campaign row whose status raw value matches no known case
- **WHEN** a caller fetches campaigns
- **THEN** the fetch throws PersistenceError.fetchFailed whose underlying value is the record decoding error
- **AND** that decoding error names the campaign record type, the identifier of that campaign, the status field, and the unresolved raw value
- **AND** no campaign is returned with a substituted ongoing status

#### Scenario: Known raw values convert unchanged

- **WHEN** every stored raw value in a row matches a known case
- **THEN** the conversion returns the same domain value as before this change

##### Example: conversion outcome by stored raw value

| Stored raw value | Result |
| ---------------- | ------ |
| `"pending"` | converts to the pending case |
| `"received"` | converts to the received case |
| `"legacy-status"` | read throws `PersistenceError.fetchFailed` carrying the decoding error |
| `""` | read throws `PersistenceError.fetchFailed` carrying the decoding error |
