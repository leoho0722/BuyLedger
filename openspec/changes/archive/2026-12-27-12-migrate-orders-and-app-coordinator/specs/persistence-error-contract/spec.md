## MODIFIED Requirements

### Requirement: Currency metadata preserves cache and API error categories

CurrencyMetadataService SHALL read and write the currency cache of the shared database. It SHALL throw CurrencyMetadataServiceError.persistence(.emptyCodeList) when a refresh receives an empty code list and SHALL leave existing cached codes unchanged. Other cache fetch and save failures SHALL use CurrencyMetadataPersistenceError.storage(PersistenceError). CurrencyMetadataService SHALL use CurrencyMetadataServiceError to distinguish api(APIError) from persistence(CurrencyMetadataPersistenceError). Neither error type SHALL conform to Equatable.

#### Scenario: An empty code list does not clear an existing cache

- **GIVEN** the cache contains TWD and USD and is older than the refresh interval
- **WHEN** CurrencyMetadataService.refreshIfStale receives an empty code list from the exchange rate API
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

### Requirement: Domain persistence errors preserve semantic failures

A feature whose service has semantic failures SHALL name its domain error after the feature. OrderService SHALL throw OrderError with identifierCollision(id:) when createOrder or mergeOrders finds an existing order identifier. Storage failures in the OrderService operations that throw OrderError SHALL use the storage(PersistenceError) case of OrderError, and OrderError SHALL conform to the storage-failure wrapping protocol through that case so that the database write can wrap its own save failure. OrderError SHALL NOT conform to Equatable, and its identifier collision case SHALL keep carrying the identifier that explains the failure.

In the app, OrderService SHALL read and write only SwiftData: it repeats the writes that the shared database has already committed, and it provides the order read that the data migration compares with the shared database. It SHALL NOT compare a write with the content that the caller read. A write that is based on outdated content is rejected by the shared database before it reaches OrderService, as defined by `shared-ledger-database`. An order save that is based on outdated content SHALL report a conflict that carries the current order and its photos, or no order when the order was deleted. A status update SHALL report a conflict that carries the current orders when an order was merged in the meantime, and a merge SHALL report the current content of its sources when a source order changed or was deleted.

A service without semantic failures SHALL throw the shared PersistenceError directly rather than a feature-named wrapper. LookupService is such a service: its payment method edit selects the affected orders from storage inside its own transaction, so no caller-supplied order identifier can be missing, and every failure it reports is a storage failure.

#### Scenario: Duplicate order creation remains a semantic error

- **GIVEN** an order with identifier order-001 already exists
- **WHEN** OrderService.createOrder receives another order with identifier order-001
- **THEN** the service throws OrderError.identifierCollision(id: "order-001")
- **AND** the existing record is not overwritten

#### Scenario: A domain write exposes a mapped storage failure

- **WHEN** a save fails during an OrderService write
- **THEN** the service throws OrderError with storage(PersistenceError.saveFailed) carrying the bridged source error
- **AND** the failed transaction's context is discarded without reaching the store

##### Example: Order save failure

- **GIVEN** SwiftData rejects saving an order because a relationship exceeds its maximum count
- **WHEN** `OrderService.createOrder` attempts the save
- **THEN** it throws `OrderError.storage(.saveFailed(underlying:))` whose underlying error has the same domain and code as the reported error
- **AND** a later fetch does not return the order

#### Scenario: A payment method edit reports storage failures directly

- **WHEN** a save fails during LookupService.applyPaymentMethodEdit
- **THEN** the service throws PersistenceError.saveFailed carrying the bridged source error
- **AND** neither the payment method nor any order from that transaction reaches the store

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

### Requirement: Persistence boundaries use complete typed throws contracts

Every throwing database operation (including the database's store quarantine operation), PersistenceContainer throwing helper, and service closure SHALL declare a concrete typed throws contract that includes every error the boundary can emit. Raw SwiftData and Foundation errors SHALL NOT escape those boundaries as the thrown error type; a wrapped source error carried under an underlying label is not an escape, because the caller still receives the declared typed error. Service closures that only use one persistence domain SHALL use the corresponding concrete typed error; a service that combines API and persistence operations SHALL use a concrete wrapper for the complete union. The database write operation SHALL be generic over a failure type that can wrap PersistenceError, so that the caller's typed error is preserved through the transaction.

#### Scenario: A persistence-only service exposes the persistence error type

- **WHEN** a caller invokes an OrderService operation that only performs database transactions
- **THEN** the operation signature exposes PersistenceError or OrderError
- **AND** the operation does not expose any Error

##### Example: Fetching orders through the service

- **GIVEN** the database read inside `OrderService.fetchOrders` throws `PersistenceError.fetchFailed(underlying:)`
- **WHEN** a caller invokes `OrderService.fetchOrders`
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

Typed error conversion SHALL preserve successful persistence behavior, existing semantic error behavior, cache protection, and transaction discard behavior. The conversion SHALL NOT change schema, migration, store location, ordering, upsert semantics, cascade updates, deletion semantics, or seed semantics.

#### Scenario: A failed transactional write leaves no pending mutation

- **WHEN** a database write fails inside its transaction body or during save
- **THEN** the transaction's context is discarded before the typed error is thrown
- **AND** a later fetch does not observe the failed pending mutation
- **AND** a later write to the same entity does not persist the failed mutation

##### Example: Payment method edit is discarded

- **GIVEN** an edit changes a payment method and its orders, then SwiftData rejects the save because a relationship exceeds its maximum count
- **WHEN** `LookupService.applyPaymentMethodEdit` fails
- **THEN** the typed storage error is thrown after the transaction's context is discarded
- **AND** a later fetch sees the original payment method and orders

#### Scenario: Successful persistence behavior remains unchanged

- **WHEN** a persistence operation succeeds
- **THEN** it returns the same values and applies the same data changes as before the error contract change
- **AND** no schema or migration behavior changes

##### Example: Successful order update

- **GIVEN** an existing order is updated with valid values
- **WHEN** `OrderService.saveOrder` succeeds
- **THEN** a later fetch returns the updated order with the same ordering and schema behavior




---
