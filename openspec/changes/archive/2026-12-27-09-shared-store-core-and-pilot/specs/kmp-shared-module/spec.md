## ADDED Requirements

### Requirement: Debug-only shared declarations never reach a Release build

Declarations that exist only for Debug builds, namely the interop probe, synthetic test screens and fault injection, SHALL be declared in Debug-only sources of the bridge module. When the app is built without them, the build SHALL check the generated Swift modules and SHALL fail when one of these declarations is present, whichever name the build configuration has.

#### Scenario: Building for release

- **WHEN** the app is built with the Release configuration
- **THEN** the generated Swift modules contain no interop probe, no synthetic screen and no fault injection entry, and the build passes

#### Scenario: A Debug entry leaks into a build without Debug sources

- **GIVEN** a build that excludes the Debug-only sources and a fault injection entry that was moved to the common sources
- **WHEN** the app is built
- **THEN** the build fails and names the entry

#### Scenario: A Debug build with an optimized shared library

- **GIVEN** a Debug build that embeds the optimized shared library for a measurement
- **WHEN** the app is built
- **THEN** the synthetic screen is available and the check does not fail the build

### Requirement: Platform implementations are supplied when a container is created

The entry functions that create the app-wide container and an isolated environment SHALL take the platform implementations that do not depend on the storage of the app, such as the reporter for faults of shared stores. An implementation that depends on that storage, such as the write-back to SwiftData, SHALL be attached after the storage was opened. An isolated environment SHALL state when it is created whether its ledger writes need a write-back.

#### Scenario: Two environments with their own reporter

- **GIVEN** two isolated environments that were created with different fault reporters
- **WHEN** a store of the first environment reports a fault
- **THEN** only the reporter of the first environment receives it

#### Scenario: An environment without a write-back

- **GIVEN** an isolated environment that was created without the need for a write-back
- **WHEN** a test creates an order in it
- **THEN** the order is stored although no write-back was attached
