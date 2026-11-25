## MODIFIED Requirements

### Requirement: Persistence boundaries use complete typed throws contracts

Every throwing database operation (including the database's store quarantine operation), PersistenceContainer throwing helper, and service closure SHALL declare a concrete typed throws contract that includes every error the boundary can emit. Raw SwiftData and Foundation errors SHALL NOT escape those boundaries as the thrown error type; a wrapped source error carried under an underlying label is not an escape, because the caller still receives the declared typed error. Service closures that only use one persistence domain SHALL use the corresponding concrete typed error; a service that combines API and persistence operations SHALL use a concrete wrapper for the complete union. The database write operation SHALL be generic over a failure type that can wrap PersistenceError, so that the caller's typed error is preserved through the transaction.

#### Scenario: A persistence-only service exposes the persistence error type

- **WHEN** a caller invokes an OrderService operation that only performs database transactions
- **THEN** the operation signature exposes PersistenceError or the appropriate OrderPersistenceError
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

### Requirement: Store quarantine uses a separate typed recovery error

The database's store quarantine operation SHALL use PersistenceRecoveryError with directoryResolutionFailed, directoryCreationFailed, and fileMoveFailed(fileName:) cases, each carrying the bridged source error under an underlying label whose type is constrained to Error and Sendable. PersistenceRecoveryError SHALL NOT conform to Equatable. The operation SHALL return nil and SHALL NOT create a recovery directory when no known store file exists. The database's quarantine operation SHALL perform the move for the production store location and SHALL return nil without touching the file system for an in-memory database. PersistenceRecoveryError SHALL keep conforming to LocalizedError because its description is shown in the persistence failure screen, and that description SHALL remain the source error localized description.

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
- **THEN** the shown text is the localized description of the source error
