## MODIFIED Requirements

### Requirement: Every order carries a payment receipt status

The system SHALL provide a payment receipt status on every order with exactly two values: pending ("待收款") and received ("已收款"). New orders SHALL default to pending, and a schema migration or an import into the shared database SHALL keep the receipt status stored on each existing order.

#### Scenario: Default receipt status

- **WHEN** an order is created without an explicit receipt status
- **THEN** the order's receipt status is pending




---
