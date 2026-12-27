## MODIFIED Requirements

### Requirement: A service a test does not override fails the test that calls it

When a unit test exercises code that calls an operation of a test double the test did not set, the test SHALL fail at that call rather than receiving an empty or default value. A test SHALL set only the operations it expects to be called, and setting one operation of a double SHALL leave its other operations failing when called.

#### Scenario: A missing override fails the test

- **GIVEN** code that calls `CurrencyMetadataService.fetchCodes`
- **WHEN** a test runs that code without setting `fetchCodes`
- **THEN** the test fails and the failure names `CurrencyMetadataService.fetchCodes`

#### Scenario: Setting one operation keeps the others strict

- **GIVEN** a test that sets only `CurrencyMetadataService.fetchCodes`
- **WHEN** the code under test also calls `CurrencyMetadataService.refreshIfStale`
- **THEN** the test fails and the failure names `CurrencyMetadataService.refreshIfStale`
