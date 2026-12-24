## ADDED Requirements

### Requirement: Migration summaries sent off device carry no personal content

When a data migration attempt ends, the app SHALL record at most one non-fatal report for that attempt containing only the outcome code, the duration in whole seconds, the record count of each entity, the code and count of each issue kind, and the app version. The report SHALL NOT contain customer names, notes, amounts, reference data names, order identifiers or photo content.

#### Scenario: Reporting a completed import

- **GIVEN** a completed import of data that includes the customer name `Wang Xiaoming`
- **WHEN** the migration summary is recorded through an injected telemetry recorder
- **THEN** the recorded keys are limited to the listed fields and no recorded value contains `Wang Xiaoming` or any order identifier

#### Scenario: Reporting an aborted import

- **GIVEN** an import aborted because of a duplicate order identifier
- **WHEN** the migration summary is recorded
- **THEN** the report carries the outcome code and the `duplicateOrderID` count of 1, and not the identifier
