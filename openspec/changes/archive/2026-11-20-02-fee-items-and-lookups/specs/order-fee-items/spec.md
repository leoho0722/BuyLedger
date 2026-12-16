## Purpose

Defines user-defined fee items: how each fee item is calculated, how an order stores its fees as snapshots, how fees are brought in from the order source, the order source and payment method combination, and the fee items marked for new orders, how renaming or deleting a fee item, payment method or order source affects stored configuration and orders, and how cost breakdowns present fee items. The order total-cost formula itself is specified by `order-financial-formula`, and the quote's suggested price by `quote-pricing-formula`.

## ADDED Requirements

### Requirement: A fee item defines how one fee is calculated

The app SHALL let the user define fee items, each with a name, a calculation of either a fixed amount or a rate, a rate base used only by rate items, a rounding mode, a default value, and whether the item is applied to new orders. The rate base SHALL be either the foreign card payment amount, which is the item cost plus the foreign domestic shipping, or the charged amount, which is the original charged amount unaffected by any cardless supplement or deduction. The rounding mode SHALL be one of: unrounded, round up to an integer, round half up to an integer, or round down to an integer. A rate value SHALL be stored as a fraction from 0 to 1, and a fixed amount SHALL be stored in TWD and SHALL NOT be negative.

#### Scenario: A rate item with the foreign card payment base

- **WHEN** the user defines a fee item named 刷卡手續費 as a 1.5% rate on the foreign card payment amount, unrounded, applied to new orders
- **THEN** the fee item stores the rate 0.015, the foreign card payment base, the unrounded mode, and the applied-to-new-orders flag

#### Scenario: A fixed amount item

- **WHEN** the user defines a fee item named 包材費 as a fixed amount of 30
- **THEN** the fee item stores the fixed calculation and the default value 30 in TWD

### Requirement: A fee entry's amount follows its calculation, base and rounding

The amount of a fee entry SHALL be its value for a fixed amount entry, and its base amount multiplied by its value for a rate entry, where the base amount is the order's foreign card payment amount or its charged amount according to the entry's rate base. The entry's rounding mode SHALL then be applied to that result. Every surface that computes the amount of a fee entry SHALL use this one calculation, so that no two surfaces compute a different amount for the same entry.

#### Scenario: Amounts across calculations, bases and rounding modes

- **WHEN** the amount of each fee entry is computed for an order with item cost 1000, foreign domestic shipping 33 and charged amount 1770
- **THEN** each amount equals the value in the table

##### Example: fee entry amounts

| Entry | Calculation | Base | Value | Rounding | Amount |
| --- | --- | --- | --- | --- | --- |
| 刷卡手續費 | rate | foreign card payment (1033) | 0.015 | unrounded | 15.495 |
| 平台手續費 | rate | charged amount (1770) | 0.05 | round up | 89 |
| 金流手續費 | rate | charged amount (1770) | 0.02 | unrounded | 35.4 |
| 金流手續費 | rate | charged amount (1770) | 0.02 | round half up | 35 |
| 金流手續費 | rate | charged amount (1770) | 0.02 | round down | 35 |
| 包材費 | fixed | none | 30 | unrounded | 30 |

### Requirement: An order stores its fees as snapshots that later lookup changes do not alter

Each order SHALL store its fees as a list of fee entries, and each entry SHALL carry the name, calculation, rate base, rounding mode, value, and origin it had when it was brought in or added. The origin SHALL be one of: the order source, the payment method, or other. An order SHALL hold at most one entry per fee item name. Changing a fee item's settings, changing an order source's configuration, or deleting a fee item SHALL NOT change the entries or the computed amounts of orders that already exist.

#### Scenario: Changing a fee item's rate leaves existing orders unchanged

- **GIVEN** an existing order whose 平台手續費 entry has the rate 0.05
- **WHEN** the user changes the 蝦皮 order source's 平台手續費 to 0.06
- **THEN** the existing order's entry still has the rate 0.05 and its profit is unchanged, while 蝦皮's configuration holds 0.06

#### Scenario: Deleting a fee item keeps it on existing orders

- **WHEN** the user deletes the fee item 包材費 that an existing order has an entry for
- **THEN** the existing order keeps its 包材費 entry and amount

### Requirement: Renaming or deleting lookup items propagates to configurations and orders

Renaming a fee item SHALL rename the matching entries on every order and the matching fee references in every order source configuration, without changing values or calculations. Deleting a fee item SHALL remove its references from every order source configuration and SHALL keep the entries on existing orders. Renaming an order source or a fee item SHALL update it in place and keep its configuration. Whenever renaming a fee item leaves an order with two entries of the same name, whether or not the rename is a merge, the two SHALL be combined into one: when both share the calculation and rate base and are unrounded, its value SHALL be the sum of the two values; otherwise it SHALL be an unrounded fixed amount equal to the sum of the two computed amounts, so that the order's total cost is unchanged; the combined entry SHALL keep the origin and the position in the list of the entry that already had that name. Renaming a payment method SHALL rename it in every order source's accepted payment methods, and when an order source then accepts the same payment method twice it SHALL keep the fees of the payment method whose name already existed. Deleting a payment method SHALL remove it from every order source's accepted payment methods. Deleting an order source SHALL delete its configuration and SHALL keep the entries on existing orders. Each of these writes SHALL be applied in the same transaction as the lookup change, so that a failure leaves both unchanged.

#### Scenario: Renaming a fee item updates orders and sources

- **WHEN** the user renames the fee item 金流手續費 to 金流費
- **THEN** orders with a 金流手續費 entry now have a 金流費 entry with the same value, and every order source combination referring to 金流手續費 now refers to 金流費

#### Scenario: A failed rename changes nothing

- **WHEN** the store rejects the write while renaming a fee item
- **THEN** the fee item, the order source configurations, and the orders keep their previous names

#### Scenario: A rename that is not a merge still combines same-name entries

- **GIVEN** the fee item 包材費 was deleted while order A kept a 包材費 entry of fixed 30, and order A also has a 運費補貼 entry of fixed 20
- **WHEN** the user renames the fee item 運費補貼 to 包材費, which no longer exists in the lookup
- **THEN** order A has a single 包材費 entry of fixed 50, unrounded

#### Scenario: Deleting a payment method removes it from accepted lists

- **WHEN** the user deletes the payment method LINE Pay that the order source 官網 accepts
- **THEN** 官網 no longer accepts LINE Pay, and orders that used LINE Pay keep their stored payment method and entries
