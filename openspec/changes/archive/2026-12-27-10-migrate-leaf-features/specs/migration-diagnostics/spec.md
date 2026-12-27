## MODIFIED Requirements

### Requirement: Formula reconciliation compares both formula implementations on the device data

The app SHALL reconcile the financial formulas on the device's own data as long as both implementations exist: for every order in one SwiftData snapshot, the order financial results computed by the Swift formulas SHALL be compared with the results computed by the shared formulas through a diagnostic entry of the shared module that takes and returns canonical decimal strings. The monthly revenue, cost, profit and margin of the dashboard SHALL NOT be reconciled any more, because the shared formulas are their only implementation once the dashboard is backed by the shared store. The reconciliation SHALL run with every daily comparison and on demand from the status screen. A difference SHALL be recorded as a `formulaMismatch` issue with the order identifier and the formula result name, without amounts. The status screen SHALL show the number of reconciliations, the number of mismatches and the time of the last reconciliation.

#### Scenario: Reconciling equal results

- **GIVEN** orders in two currencies, a merged order and an order with a percentage fee
- **WHEN** the formula reconciliation runs
- **THEN** every result of every order is equal on both sides, and the mismatch count stays 0

#### Scenario: A formula result differs

- **GIVEN** a shared formula that rounds the profit of order `A0002` differently
- **WHEN** the formula reconciliation runs
- **THEN** one `formulaMismatch` issue names `A0002` and the profit result, and contains no amount
