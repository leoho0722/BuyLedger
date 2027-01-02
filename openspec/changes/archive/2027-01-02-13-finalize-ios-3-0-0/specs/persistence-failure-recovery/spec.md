## MODIFIED Requirements

### Requirement: Degraded launch blocks the normal interface

When the launch outcome of the primary ledger store is degraded, the app SHALL present a full-screen failure state and SHALL NOT render the normal navigation surfaces. The failure state SHALL state that the data cannot be opened, that the original data remains intact on the device, and that the user must not add or modify data. While the switch procedure of a pending legacy import runs, the launch outcome is that of the SwiftData store. After the switch to the shared database is recorded, the app SHALL NOT open the SwiftData store, and the failure of the shared database is handled as defined by `primary-store-switch`. A migration state written by a newer build SHALL take precedence: the app SHALL then show the blocking screen that asks for a newer build instead of the failure state.

#### Scenario: Degraded launch shows only the failure screen

- **GIVEN** no migration state written by a newer build
- **WHEN** the app launches with a degraded outcome
- **THEN** the failure screen is the only content rendered and no tab bar or sidebar navigation element is present

#### Scenario: Healthy launch is never blocked

- **WHEN** the app launches with a healthy outcome
- **THEN** the failure screen is absent, and the normal interface renders unless the data migration has to finish first or blocks the launch

#### Scenario: Failure state is decided before first render

- **WHEN** the app launches with a degraded outcome
- **THEN** the failure screen is the first content presented, without an intermediate frame showing the normal interface

#### Scenario: SwiftData is not opened after the switch

- **GIVEN** the migration state records the shared database as the primary store, the shared database opens, and the SwiftData store file cannot be read
- **WHEN** the app launches
- **THEN** the failure screen is absent, the normal interface renders, and the SwiftData store is not opened

### Requirement: A single production container is resolved once per process

The app SHALL open the production SwiftData store at most once per process, and only when the launch decision of `primary-store-switch` requires a legacy import. The composition root SHALL be the only caller of the factory that constructs the production container, SHALL pass the resulting database as a parameter to the import, and SHALL NOT expose the container through a static accessor. No service, shared store or view SHALL read or write ledger data through that container.

#### Scenario: A switched device launches

- **GIVEN** the migration state records the shared database as the primary store
- **WHEN** the app launches
- **THEN** the production container factory is not called

#### Scenario: A pending import opens the store once

- **GIVEN** a SwiftData store file and no recorded switch or retirement
- **WHEN** the app launches and the import and the switch complete
- **THEN** the production container factory was called exactly once, by the composition root

#### Scenario: A UI test launch does not open the production store

- **WHEN** the app launches with the UI test flag
- **THEN** the production container factory is not called, and a launch that asks for an import uses the container that the test harness provides
