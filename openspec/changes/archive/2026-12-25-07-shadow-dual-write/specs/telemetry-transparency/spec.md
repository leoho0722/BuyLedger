## ADDED Requirements

### Requirement: Shadow comparison reports carry no personal content

After each comparison during the shadow period, and after each landing, the app SHALL record at most one non-fatal report containing only the comparison or landing result, the record count of each entity, the entity types that differed, the shadow period length in days, the numbers of writes, comparisons, mismatches and lost queues, the numbers of formula reconciliations and formula mismatches, and for a landing the numbers of inserted, updated and removed records and the duration in whole seconds. The report SHALL NOT contain user-entered content, identifiers or amounts.

#### Scenario: Reporting a mismatch

- **GIVEN** a comparison in which the order entity differs
- **WHEN** the report is recorded through an injected telemetry recorder
- **THEN** the report lists `order` as the differing entity type and contains no order identifier or customer name

#### Scenario: Reporting a landing

- **GIVEN** a landing that inserted 2 orders and removed 1 category
- **WHEN** the report is recorded through an injected telemetry recorder
- **THEN** the report carries the counts 2 inserted and 1 removed and no order identifier or category name
