## MODIFIED Requirements

### Requirement: A single production container is resolved once per process

The app entry point SHALL open the production SwiftData store exactly once per process and SHALL pass the resulting database as a parameter to every object that needs it. That database SHALL be the only production consumer of the container from that launch, and every service SHALL reach storage only through the database that it receives. The factory that constructs the production container SHALL be called only by the app's launch configuration, and the container SHALL NOT be exposed through a static accessor.

#### Scenario: The app opens the store once

- **WHEN** the app launches
- **THEN** the production container factory is called exactly once in the app's source, by the launch configuration
- **AND** the migration service, the launch presentation and the crash report use the outcome of that call

#### Scenario: A UI test launch does not open the production store

- **WHEN** the app launches with the UI test flag
- **THEN** the test harness provides the container and the database, and the production container factory is not called

#### Scenario: Services do not construct or share their own production container

- **WHEN** a service needs storage
- **THEN** it performs its work through the database that it receives rather than invoking the production container factory
- **AND** no source file references a shared static container accessor

#### Scenario: The app scene does not attach the production container

- **WHEN** the app builds its window scene
- **THEN** it does not attach the production container to the view hierarchy
- **AND** the launch preparation, which receives the bootstrap status and the migration state, decides whether to block the normal interface
