## MODIFIED Requirements

### Requirement: Features reach storage and the network only through services

Feature views, coordinators and store factories SHALL reach persistence, network, preferences and configuration only through shared stores, or through services and operations that they receive as parameters. Outside the Data folder of a feature, no source file under Features SHALL reference the database, HTTP client, user defaults store or app configuration store types, and no source file of the app SHALL import SwiftData. No service SHALL receive or create another service. Client, store, and database types SHALL expose only technical operations, so that an operation whose signature carries a business term belongs to a service instead.

A source scan SHALL enforce the feature and service rules across the whole source tree. Before matching, the scan SHALL strip line, documentation, and block comments. Failures SHALL name the file, the line, and the offending reference. When the scan cannot locate the source root, it SHALL fail rather than skip.

#### Scenario: A feature view that uses the database directly fails the scan

- **WHEN** a view under Features outside a Data folder receives the database as an initializer parameter
- **THEN** the scan fails, naming the file, the line, and the database reference

#### Scenario: A service inside a feature's Data folder may use the database

- **WHEN** a service file under a feature's Data folder receives the database as a parameter
- **THEN** the scan does not flag it

#### Scenario: A service that depends on another service fails the scan

- **WHEN** a service receives another service as an initializer parameter, or creates one
- **THEN** the scan fails, naming the file, the line, and the service reference

#### Scenario: A missing source root fails rather than skips

- **WHEN** the scan cannot resolve the source root
- **THEN** it reports a failure instead of skipping

---
### Requirement: A feature-owned service is used only by its feature

A service whose data belongs to one feature SHALL live in that feature's Data folder and SHALL be used only by that feature's own files. No Swift service SHALL read or write the records of the ledger: orders, campaigns and lookup items are reached only through the shared stores and repositories. A screen that needs another feature's data or writes SHALL NOT use that feature's service: its shared store SHALL read the shared ledger queries and SHALL write through the shared repository that owns the records. Services that do not belong to any single feature remain in the Core layer. The composition root and the test support are not subject to this rule, because creating every service is their purpose.

A source scan SHALL enforce these rules. It SHALL map each service to the folder that declares it, and SHALL fail when a source file under another feature's folder references that service, naming the file, the line, and the service. Before matching, the scan SHALL strip comments and string literals, and when it cannot locate the source root or finds no service declaration it SHALL fail rather than skip.

#### Scenario: A feature that obtains another feature's service fails the scan

- **WHEN** a source file under the campaigns feature references a service that the orders feature declares
- **THEN** the scan fails, naming the file, the line, and that service

#### Scenario: A feature obtains its own service

- **WHEN** a source file under the lookups feature references a service that the lookups feature declares
- **THEN** the scan does not flag it

#### Scenario: Core services stay available to every feature

- **WHEN** a source file of a feature references a service declared under the Core layer, such as the currency metadata service
- **THEN** the scan does not flag it

#### Scenario: Cross-feature work goes through the shared repository

- **WHEN** the user adds a new category from the order form
- **THEN** the store of the order form writes the category through the shared lookup repository, and no file of the orders feature references a service of the lookups feature

---
### Requirement: Swift code receives its dependencies through initializers

After Phase 4, every Swift type of the iOS app that uses a service, a client, a store, a database, a platform capability, the current time, the calendar, the time zone, the locale, a clock or a source of identifiers SHALL receive it as an initializer or function parameter without a default value. One composition root in `App/` SHALL create the production instances once for each process, and it SHALL be the only production code that creates the handle of the shared database or reads the current time, the calendar, the time zone, the locale or random identifiers from the system. A view MAY read the display locale and the display time zone from the SwiftUI environment, unless another specification forbids it for that screen. UI tests SHALL supply their database, fixed time and injected failures through the same composition root. A test double SHALL fail the test when an operation that the test did not set is called. No source file of the app or its tests SHALL import `Dependencies` or reference a shared static database, and the project SHALL NOT reference the `swift-dependencies` package. A source scan SHALL enforce the import, database and system value rules across the app and unit test sources, and SHALL fail when a source root is missing.

#### Scenario: Scanning for the dependency package

- **WHEN** the sources under `apps/ios` are scanned for an import of `Dependencies`
- **THEN** no match is found and the project file lists no `swift-dependencies` package

#### Scenario: Reading the system time outside the composition root fails the scan

- **GIVEN** a production file outside the composition root that creates the current date with `Date()`
- **WHEN** the source scan runs
- **THEN** the scan fails, naming the file and the line

#### Scenario: An unset operation of a test double is called

- **GIVEN** a test that passes a double and sets only its read operation
- **WHEN** the code under test calls the write operation of the double
- **THEN** the test fails and names the operation

#### Scenario: A UI test launches with a fixed time

- **GIVEN** a UI test that launches the app with a reference time argument
- **WHEN** the composition root creates the process-wide objects
- **THEN** every object receives the reference time, and exactly one handle of the shared database is created
