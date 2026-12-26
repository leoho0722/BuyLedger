## MODIFIED Requirements

### Requirement: Degraded launch blocks the normal interface

When the launch outcome of the primary ledger store is degraded, the app SHALL present a full-screen failure state and SHALL NOT render the normal navigation surfaces. The failure state SHALL state that the data cannot be opened, that the original data remains intact on the device, and that the user must not add or modify data. While the migration state records SwiftData as the primary store, the launch outcome is that of the SwiftData store. After the switch to the shared database is recorded, a degraded SwiftData store SHALL NOT block the normal interface, and the failure of the shared database is handled as defined by `primary-store-switch`. A migration state written by a newer build SHALL take precedence: the app SHALL then show the blocking screen that asks for a newer build instead of the failure state.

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

#### Scenario: SwiftData fails to open after the switch

- **GIVEN** the migration state records the shared database as the primary store and the shared database opens
- **WHEN** the app launches and the SwiftData store fails to open
- **THEN** the failure screen is absent and the normal interface renders

### Requirement: A single production container is resolved once per process

The app entry point SHALL open the production SwiftData store exactly once per process and SHALL inject the resulting database into the dependency system before the first dependency that needs it is resolved. The injected database SHALL be the only production consumer of the container from that resolution, and every service SHALL reach storage only through the database dependency. When no database has been injected, resolving the live value of the database dependency SHALL fail immediately instead of opening another container. The factory that constructs the production container SHALL be called only by the app's launch configuration, and the container SHALL NOT be exposed through a static accessor.

#### Scenario: The app opens the store once

- **WHEN** the app launches
- **THEN** the production container factory is called exactly once in the app's source, by the launch configuration
- **AND** the migration service, the root state and the crash report use the outcome of that call

#### Scenario: A UI test launch does not open the production store

- **WHEN** the app launches with the UI test flag
- **THEN** the test harness provides the container and the database, and the production container factory is not called

#### Scenario: Services do not construct or share their own production container

- **WHEN** a service needs storage
- **THEN** it performs its work through the database dependency rather than invoking the production container factory
- **AND** no source file references a shared static container accessor

#### Scenario: The app scene does not attach the production container

- **WHEN** the app builds its window scene
- **THEN** it does not attach the production container to the view hierarchy
- **AND** the launch preparation, which receives the bootstrap status and the migration state, decides whether to block the normal interface
