# customer-summary Specification

## Purpose

TBD - created by archiving change 'tca-view-store-refactor'. Update Purpose after archive.

## Requirements

### Requirement: Customers screen aggregates orders into per-customer summaries

The customers screen SHALL derive its rows entirely from the existing orders, grouping orders by customer name. For each customer the screen SHALL report the customer's order count, total spent, and most-recent order date, and SHALL carry that customer's name and tier; the avatar component of the design system SHALL derive the initials from the name. Total spent and order count SHALL use the same revenue-attribution rule as overview totals: only realized orders count, and an order listed as a source by an existing merge result does not count alongside that result. Membership, tier, and most-recent order date SHALL still derive from all orders, so a customer with only cancelled orders remains visible with zero spent and zero counted orders. The list SHALL be sorted by total spent in descending order; customers with equal total spent SHALL be ordered by name with the lookup name ordering, and by the Unicode scalar values of the names when that ordering finds them equal, so that the order is the same on every load and on every platform. The screen SHALL NOT hold any persisted customer state of its own; when the underlying orders change, the summaries SHALL recompute from the current orders. The screen SHALL start reading the orders as soon as it is opened and SHALL read them again after every change of the ledger. It SHALL present its empty state or its rows only after orders have loaded; during its first load or after that load has failed, it SHALL present the loading and failed states defined by honest-state-feedback, and a retry SHALL show the loading state again. When a later read fails while the screen shows its rows or its empty state, the screen SHALL keep them.

#### Scenario: Aggregate orders by customer

- **WHEN** the customers screen is shown with existing orders
- **THEN** each row represents one customer with that customer's order count, total spent, and most-recent order date, and the rows are ordered by total spent descending

##### Example: three customers ranked by spend

- **GIVEN** orders: Amy(revenue=300, date=2026-03-01), Amy(revenue=200, date=2026-03-05), Bob(revenue=400, date=2026-03-02), Cara(revenue=100, date=2026-03-03)
- **WHEN** the customers screen aggregates them
- **THEN** the rows are: Amy(orderCount=2, totalSpent=500, lastOrderDate=2026-03-05), Bob(orderCount=1, totalSpent=400, lastOrderDate=2026-03-02), Cara(orderCount=1, totalSpent=100, lastOrderDate=2026-03-03), in that order

#### Scenario: Customers with equal total spent are ordered by name

- **GIVEN** orders: Bob(revenue=300), Amy(revenue=300), Cara(revenue=500)
- **WHEN** the customers screen aggregates them
- **THEN** the rows are Cara, Amy, Bob in that order, and the order is the same every time the rows are recomputed

#### Scenario: Empty state when there are no orders

- **WHEN** orders have finished loading and there are no orders
- **THEN** the customers screen shows its empty state and no customer rows

##### Example: screen state by order load state

| Order load state | Orders | Customers screen shows |
| ---------------- | ------ | ---------------------- |
| loaded | none | empty state |
| loaded | Amy(revenue=300) | Amy's row |
| loading | none | loading indicator, no empty state |
| failed | none | order load failure message with retry, no empty state |

#### Scenario: Cancelled orders do not count toward spending

- **WHEN** a customer has one realized order and one cancelled order
- **THEN** the customer's total spent and order count reflect only the realized order

#### Scenario: A customer with only cancelled orders stays visible

- **WHEN** every order belonging to a customer is cancelled
- **THEN** the customer still appears in the list with zero total spent and zero counted orders

#### Scenario: Merged orders are not double counted

- **WHEN** a customer's orders include two merge sources and their merge result
- **THEN** the customer's total spent counts the merge result once and does not additionally count the sources

#### Scenario: Orders change while the screen is open

- **GIVEN** the customers screen shows Amy(totalSpent=500) above Bob(totalSpent=400)
- **WHEN** a new order of Bob with the revenue 200 is stored
- **THEN** the screen shows Bob(totalSpent=600) above Amy(totalSpent=500) without a loading indicator

#### Scenario: Retrying after a failed load

- **GIVEN** the customers screen shows the order load failure message
- **WHEN** the user activates the retry control and the read succeeds
- **THEN** the screen shows the loading indicator and then the customer rows

#### Scenario: A later read fails

- **GIVEN** the customers screen shows its rows
- **WHEN** an order changes and the read that follows fails
- **THEN** the screen keeps its rows and shows no failure message
