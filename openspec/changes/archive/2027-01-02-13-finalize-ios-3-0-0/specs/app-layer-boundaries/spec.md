## MODIFIED Requirements

### Requirement: A feature-owned service is used only by its feature

A service whose data belongs to one feature SHALL live in that feature's Data folder and SHALL be used only by that feature's own files. Each feature SHALL have at most one service that is built on the SwiftData database. Services that wrap a system framework rather than the database are not counted. The SwiftData database is read only for a pending import: the orders, the campaigns with their reminder links and the lookup items are read through one read-only reader for each feature, declared in the Data folder of that feature and created only by the migration composition. No feature SHALL write its records to that database. A screen that needs another feature's data or writes SHALL NOT use that feature's service: its shared store SHALL read the shared ledger queries and SHALL write through the shared repository that owns the records. Services that do not belong to any single feature remain in the Core layer. The composition root and the test support are not subject to this rule, because creating every service is their purpose.

A source scan SHALL enforce these rules. It SHALL map each service to the folder that declares it, and SHALL fail when a source file under another feature's folder references that service, naming the file, the line, and the service. It SHALL also fail when a feature's Data folder declares more than one service built on the database, naming the feature and the services. Before matching, the scan SHALL strip comments and string literals, and when it cannot locate the source root or finds no service declaration it SHALL fail rather than skip.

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

#### Scenario: A second database-backed service in a feature fails the scan

- **WHEN** a feature's Data folder declares two services that are created with the database
- **THEN** the scan fails, naming the feature and both services

##### Example: database-backed services per feature after this change

| Feature | Database-backed services |
| ------- | ------------------------ |
| App | persistence recovery service |
