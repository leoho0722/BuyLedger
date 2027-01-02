## RENAMED Requirements

FROM: ### Requirement: The design system does not reference domain types or the application architecture framework
TO: ### Requirement: The design system does not reference domain types or shared presentation code

## REMOVED Requirements

### Requirement: Feature actions are grouped by who is allowed to send them

**Reason**: TCA actions no longer exist in the iOS app; shared stores receive intents only through the single send function of their facade, and cross-feature communication uses store outputs.
**Migration**: Use the facade rules of `shared-presentation-store` ("Swift reaches a shared store only through a non-generic facade") and route outputs through the platform coordinators.

### Requirement: A screen backed by a shared store is hosted by its parent feature

**Reason**: The hosting rule applied only while TCA parents presented migrated screens during Phase 4.
**Migration**: Screens are presented by the platform coordinators as required by `shared-presentation-store` ("The platform coordinators own navigation and launch presentation"); the rule that shared stores reach storage only through repositories and platform capabilities only through platform bindings continues in "Shared stores reach storage and platform capabilities only through repositories and bindings".

### Requirement: Dependencies are accessed through dependency value properties

**Reason**: The `swift-dependencies` package leaves the app together with TCA, so there are no dependency keys, dependency value properties or test values left to govern.
**Migration**: Pass dependencies as initializer parameters as required by "Swift code receives its dependencies through initializers", which also keeps the rule that no source file references a shared static persistence container and the rule that an unset operation of a test double fails the test.

## ADDED Requirements

### Requirement: Shared stores reach storage and platform capabilities only through repositories and bindings

A shared store SHALL reach storage only through shared repositories and platform capabilities only through the platform bindings, and SHALL NOT reference SQLDelight query types or platform APIs directly.

#### Scenario: Scanning shared store sources

- **WHEN** the `commonMain` sources of the `:presentation` module are scanned for SQLDelight query types and platform APIs
- **THEN** no store references them directly

### Requirement: The iOS app does not depend on TCA

After Phase 4, no source file of the iOS app or its tests SHALL import `ComposableArchitecture`, and the project SHALL NOT reference the `swift-composable-architecture` package.

#### Scenario: Scanning for the framework

- **WHEN** the Swift sources under `apps/ios` are scanned, outside comments and string literals, for an import of or a reference to `ComposableArchitecture`
- **THEN** no match is found and the project file lists no `swift-composable-architecture` package

### Requirement: Swift code receives its dependencies through initializers

After Phase 4, every Swift type of the iOS app that uses a service, a client, a store, a database, a platform capability, the current time, the calendar, the time zone, the locale, a clock or a source of identifiers SHALL receive it as an initializer or function parameter without a default value. One composition root in `App/` SHALL create the production instances once for each process, and it SHALL be the only production code that creates the persistence container or reads the current time, the calendar, the time zone, the locale or random identifiers from the system. A view MAY read the display locale from the SwiftUI environment. UI tests SHALL supply their database, fixed time and injected failures through the same composition root. A test double SHALL fail the test when an operation that the test did not set is called. No source file of the app or its tests SHALL import `Dependencies` or reference a shared static persistence container, and the project SHALL NOT reference the `swift-dependencies` package. A source scan SHALL enforce the import, container and system value rules across the app and unit test sources, and SHALL fail when a source root is missing.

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
- **THEN** every object receives the reference time, and exactly one persistence container is created

## MODIFIED Requirements

### Requirement: A store-bound view only receives its own feature's store

A view that shows the content of a shared store SHALL receive only the view state of that store, or the host of that store when it binds input fields, together with the function that sends the intents of that store. It SHALL NOT receive the store of another screen, the coordinator of another feature or the app coordinator. Only a container view or a presentation modifier of a tab SHALL read a feature coordinator from the SwiftUI environment, and it SHALL read only the coordinator of its own tab. Among the views, only the root interface, which is the window container that creates the app coordinator, the root view, the root navigation layout and the notice about writes that failed after their screen closed, SHALL reference the app coordinator.

Data a view needs from another feature's records SHALL come from its own store, which reads the shared ledger queries. A coordinator SHALL NOT keep a copy of ledger records for a view, and it SHALL NOT pass records from one screen to another.

An intent that leads to another screen SHALL leave the store as an output that names a destination, except that selecting a row of a list whose selection the platform shows SHALL go to the coordinator of that tab directly. The app coordinator SHALL handle every destination with one navigation operation, whichever screen sent it, and a feature coordinator SHALL hand the destinations of its own screens to the same operation. An intent that changes the records of another feature SHALL be written by the store of the screen that offers it, through the shared repository that owns those records, and SHALL NOT be forwarded to another screen.

The selected app language SHALL be passed to a view as an initializer parameter or read from the locale of the SwiftUI environment. Only the root view SHALL read the language from the app coordinator. A source guard SHALL compare the feature views that read the language from the app coordinator with an exact whitelist, which contains only the root view, and SHALL fail on either an addition or a removal.

#### Scenario: A feature view no longer names the root store

- **WHEN** a view that presents one feature's content is inspected
- **THEN** it declares the view state or the host of its own store and a function that sends intents, and it does not reference the app coordinator

#### Scenario: Cross-feature intent is written by the screen's own store

- **GIVEN** a campaign detail that lists the order A1, whose payment is not received yet
- **WHEN** the user marks the payment of A1 as received on the campaign detail
- **THEN** the store of the campaign detail writes the new receipt status of A1 through the shared order repository, and no output asks another screen to write it

#### Scenario: A delegated intent reuses one navigation operation

- **WHEN** two screens send an output with the same destination
- **THEN** both are handled by the same navigation operation and produce the same navigation state

##### Example: two sources open the form of a new order

- **GIVEN** two windows, neither of which presents a form
- **WHEN** in one window the overview, and in the other window the order list, sends an output with the form of a new order as its destination
- **THEN** in both windows the selected tab is the orders tab and one form is presented there, and both forms are created from the same request

#### Scenario: The root-host whitelist is exact

- **WHEN** the set of feature views that read the language from the app coordinator is compared against the whitelist
- **THEN** any addition or removal fails the check

#### Scenario: Language is a parameter, not a projection

- **WHEN** a feature view needs the selected app language
- **THEN** it receives the language as an initializer parameter or reads the locale of the SwiftUI environment

#### Scenario: Feature split navigation does not receive the root store

- **GIVEN** orders, campaigns and More each own a split navigation container
- **WHEN** their navigation views are inspected
- **THEN** each view reads only the coordinator of its own tab, and a destination in another tab leaves the view as an output of its store

### Requirement: Features reach storage and the network only through services

Feature views, coordinators and store factories SHALL reach persistence, network, preferences and configuration only through shared stores, or through services and operations that they receive as parameters. Outside the Data folder of a feature, no source file under Features SHALL reference the database, HTTP client, user defaults store or app configuration store types, and none SHALL reference SwiftData context or container types. No service SHALL receive or create another service. Client, store, and database types SHALL expose only technical operations, so that an operation whose signature carries a business term belongs to a service instead.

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

### Requirement: A feature-owned service is used only by its feature

A service whose data belongs to one feature SHALL live in that feature's Data folder and SHALL be used only by that feature's own files. Each feature SHALL have at most one service that is built on the SwiftData database; the records of one feature in that database belong to that service even when they are of several types. The lookup kinds and the fee items SHALL therefore be read and written there through one lookup service owned by the lookups feature, and campaign reminder links through the campaign service. Services that wrap a system framework rather than the database are not counted. A screen that needs another feature's data or writes SHALL NOT use that feature's service: its shared store SHALL read the shared ledger queries and SHALL write through the shared repository that owns the records. Services that do not belong to any single feature remain in the Core layer. The composition root and the test support are not subject to this rule, because creating every service is their purpose.

A source scan SHALL enforce these rules. It SHALL map each service to the folder that declares it, and SHALL fail when a source file under another feature's folder references that service, naming the file, the line, and the service. It SHALL also fail when a feature's Data folder declares more than one service built on the database, naming the feature and the services. Before matching, the scan SHALL strip comments and string literals, and when it cannot locate the source root or finds no service declaration it SHALL fail rather than skip.

#### Scenario: A feature that obtains another feature's service fails the scan

- **WHEN** a source file under the campaigns feature references the order service
- **THEN** the scan fails, naming the file, the line, and the order service

#### Scenario: A feature obtains its own service

- **WHEN** a source file under the lookups feature references the lookup service
- **THEN** the scan does not flag it

#### Scenario: Core services stay available to every feature

- **WHEN** a source file of a feature references a service declared under the Core layer, such as the currency metadata service
- **THEN** the scan does not flag it

#### Scenario: Cross-feature work goes through the shared repository

- **WHEN** the user adds a new category from the order form
- **THEN** the store of the order form writes the category through the shared lookup repository, and no file of the orders feature references the lookup service

#### Scenario: A second database-backed service in a feature fails the scan

- **WHEN** a feature's Data folder declares two services that are created with the database
- **THEN** the scan fails, naming the feature and both services

##### Example: database-backed services per feature after this change

| Feature | Database-backed services |
| ------- | ------------------------ |
| Campaigns | campaign service |
| Lookups | lookup service |
| Orders | order service |
| App | persistence recovery service |

#### Scenario: The lookup kinds share one service

- **WHEN** the access to the lookups feature's records in the SwiftData database is inspected
- **THEN** order sources with their fee and accepted payment method configuration, categories, payment methods, reconciliation statuses and fee items are read and written through the single lookup service

### Requirement: The design system does not reference domain types or shared presentation code

The design system layer SHALL NOT reference any type declared in the app's domain layer, SHALL NOT import a shared Kotlin module, and SHALL NOT reference the types that host shared stores.

A reusable component that needs a domain-shaped value SHALL receive that value as primitives or as a type the design system itself declares, and the calling feature SHALL perform the conversion. A component whose entire content is a mapping from one domain type to a visual value SHALL be moved to the feature that owns that domain type, rather than kept in the design system behind an indirection.

A design system component that needs a time-based effect SHALL obtain it from the platform's structured concurrency primitives, so that the design system carries no dependency on the objects that the app creates at launch.

This constraint is narrower than the layer rule that forbids Core and Shared from referencing feature types: it applies to the design system sub-layer only, and the rest of the shared layer remains free to depend on the domain layer.

An automated scan SHALL enforce the rule about domain types, and the scan SHALL be shown to fail when a violation is introduced.

The scan's inventory of domain type names SHALL be built from every source file under the domain directory, with no directory-based exclusion. A scan that silently skips part of the domain directory omits those names and passes regardless of what the design system references, which is indistinguishable from a passing scan by its result alone.

#### Scenario: A design system component does not name a domain type

- **WHEN** the design system source files are scanned for the top-level declaration names of the domain layer
- **THEN** no design system file references any of them outside comments and string literals

#### Scenario: A component receiving domain-shaped data takes primitives

- **GIVEN** a reusable sheet that reports a newly created payment method to its caller
- **WHEN** the sheet reports the result
- **THEN** it passes the name and each classification flag as separate primitive values, and the calling feature builds its own value from them

#### Scenario: A domain-to-visual mapping lives with its domain type

- **GIVEN** a helper whose only content maps an order status to a colour
- **WHEN** the design system is reviewed for domain references
- **THEN** the helper is declared alongside the order status presentation extensions in the orders feature, and no equivalent declaration remains in the design system

#### Scenario: The design system does not import shared presentation code

- **WHEN** the imports and the type references of the design system source files are inspected
- **THEN** no file imports a shared Kotlin module, and no file references a type that hosts a shared store

#### Scenario: The scan detects an introduced violation

- **GIVEN** the boundary scan passes on the current source
- **WHEN** a design system file is temporarily changed to reference a domain value type that declares only stored properties
- **THEN** the scan reports a failure, confirming the guard is effective rather than vacuously green

#### Scenario: Every domain file is part of the scanned inventory

- **WHEN** the scan builds its list of domain type names
- **THEN** the list contains the order and order status types, and contains, for every source file in the domain directory whose file name has no plus sign, the type named after that file, where the files are listed independently of the scan's own file listing

##### Example: file names map to inventory entries

| Domain file | Name required in the inventory |
| ----------- | ------------------------------ |
| LedgerCustomer.swift | LedgerCustomer |
| OrderStatus.swift | OrderStatus |
| PaymentMethodFlags.swift | PaymentMethodFlags |
| LedgerOrder+Samples.swift | none, the file extends a type declared elsewhere |

### Requirement: Core and Shared do not reference Feature types

The app's Core and Shared layers SHALL NOT reference any type declared under Features. Dependencies SHALL point downward only: a feature may use Core and Shared, and neither Core nor Shared may know that any particular feature exists.

When a type currently declared under a feature is needed by Core or Shared, it SHALL be moved down to the layer that needs it rather than referenced upward. An API client that a Core service uses belongs in Core's networking layer; a fallback data table that a Core domain type reads belongs in Core's domain layer.

The composition root, which creates the production instances at launch, and the UI test harness, which supplies test doubles to it, legitimately know all features and therefore SHALL NOT live under Core. They SHALL live under App, alongside the launch configuration they serve.

Documentation comments that name a feature type by symbol reference are not dependencies and SHALL NOT be treated as violations.

#### Scenario: A Core service does not name a feature type

- **WHEN** a Core service needs an API client that currently lives under a feature
- **THEN** the client is moved into Core's networking layer, and the service's initializer names no feature type

#### Scenario: A Core domain type does not read a feature-owned table

- **WHEN** a Core domain type reads a fallback table declared under a feature
- **THEN** the table is moved into Core's domain layer

#### Scenario: The UI test harness lives outside Core

- **WHEN** the UI test harness that builds the platform objects with test doubles is located
- **THEN** it sits under App alongside the launch configurator that calls it, not under Core, because it supplies the composition root and knows every feature rather than being a Core concern

#### Scenario: Symbol references in documentation are not violations

- **WHEN** a Core or Shared file names a feature type inside a documentation comment
- **THEN** it is not reported, because a comment creates no dependency




---
