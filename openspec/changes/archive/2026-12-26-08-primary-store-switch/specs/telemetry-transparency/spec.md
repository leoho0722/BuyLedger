## MODIFIED Requirements

### Requirement: Shadow comparison reports carry no personal content

After each comparison during the shadow period, after each landing, after each switch procedure, and after each comparison that follows the switch, the app SHALL record at most one non-fatal report; a comparison and the alignment it causes SHALL share one report. The report SHALL contain only the result of the comparison, landing, switch or alignment, the record count of each entity, the entity types that differed, the shadow period length in days, the numbers of writes, comparisons, mismatches and lost queues, the numbers of formula reconciliations and formula mismatches, for a landing or an alignment the numbers of inserted, updated and removed records, the number of orders whose photo neither store can provide, and for a landing, a switch or an alignment the duration in whole seconds. The report SHALL NOT contain user-entered content, identifiers or amounts.

#### Scenario: Reporting a mismatch

- **GIVEN** a comparison in which the order entity differs
- **WHEN** the report is recorded through an injected telemetry recorder
- **THEN** the report lists `order` as the differing entity type and contains no order identifier or customer name

#### Scenario: Reporting a landing

- **GIVEN** a landing that inserted 2 orders and removed 1 category
- **WHEN** the report is recorded through an injected telemetry recorder
- **THEN** the report carries the counts 2 inserted and 1 removed and no order identifier or category name

#### Scenario: Reporting a switch

- **GIVEN** a switch procedure that ended with the switch recorded
- **WHEN** the report is recorded through an injected telemetry recorder
- **THEN** the report carries the result, the record counts and the duration in whole seconds, and no checksum or identifier

#### Scenario: Reporting an alignment

- **GIVEN** a comparison after the switch that aligned 3 orders, one of which has a photo that neither store can provide
- **WHEN** the report is recorded through an injected telemetry recorder
- **THEN** one report carries the alignment result, 3 updated records and 1 order with a missing photo, and no order identifier
