## MODIFIED Requirements

### Requirement: Currency metadata preserves cache and API error categories

CurrencyMetadataService SHALL read and write the currency cache of the primary ledger store and SHALL classify its failures the same way for either store. It SHALL throw CurrencyMetadataServiceError.persistence(.emptyCodeList) when a refresh receives an empty code list and SHALL leave existing cached codes unchanged. Other cache fetch and save failures SHALL use CurrencyMetadataPersistenceError.storage(PersistenceError). CurrencyMetadataService SHALL use CurrencyMetadataServiceError to distinguish api(APIError) from persistence(CurrencyMetadataPersistenceError). Neither error type SHALL conform to Equatable.

#### Scenario: An empty code list does not clear an existing cache

- **GIVEN** the cache contains TWD and USD and is older than the refresh interval
- **WHEN** CurrencyMetadataService.refreshIfStale receives an empty code list from the exchange rate API
- **THEN** the service throws CurrencyMetadataServiceError.persistence(.emptyCodeList)
- **AND** the cache still contains TWD and USD

#### Scenario: An API failure is not classified as persistence failure

- **WHEN** CurrencyMetadataService cannot fetch supported codes because the HTTP client throws a transport failure
- **THEN** the service throws CurrencyMetadataServiceError.api carrying that transport failure

#### Scenario: A cache failure is not classified as an API failure

- **WHEN** CurrencyMetadataService cannot read or write the currency cache of the primary store
- **THEN** the service throws CurrencyMetadataServiceError.persistence with the corresponding CurrencyMetadataPersistenceError

##### Example: Cache save failure

- **GIVEN** the cache is stale and SwiftData rejects saving the currency cache because a relationship exceeds its maximum count
- **WHEN** `CurrencyMetadataService.refreshIfStale` writes the fetched codes
- **THEN** it throws `CurrencyMetadataServiceError.persistence(.storage(.saveFailed(underlying:)))` whose underlying error has the same domain and code as the reported error
