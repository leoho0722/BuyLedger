## ADDED Requirements

### Requirement: Total cost includes every shipping amount and every fee entry

An order's total cost SHALL be its item cost, plus its domestic, international and foreign domestic shipping, plus the amounts of all its fee entries. All three shipping amounts SHALL be included regardless of the payment method, because the charged amount already contains any shipping the customer paid and the shipping fields record what the seller paid out. Profit SHALL be the revenue (the charged amount plus the cardless supplement minus the cardless deduction) minus the total cost, and the margin SHALL be the profit divided by the revenue.

#### Scenario: A non-cash-on-delivery order counts its shipping

- **WHEN** an order paid by bank transfer has charged amount 1500, item cost 1000, domestic shipping 60, international shipping 100, foreign domestic shipping 0, and no fee entries
- **THEN** its total cost is 1160 and its profit is 340

#### Scenario: Fee entries add to the total cost

- **WHEN** an order has charged amount 1770, item cost 1000, domestic shipping 60, international shipping 100, foreign domestic shipping 0, and the fee entries 刷卡手續費 (rate 0.015 on the foreign card payment, unrounded), 平台手續費 (rate 0.05 on the charged amount, round up) and 金流手續費 (rate 0.02 on the charged amount, unrounded)
- **THEN** the fee amounts are 15, 89 and 35.4, the total cost is 1299.4, and the profit is 470.6

#### Scenario: Existing orders are recomputed with this formula

- **WHEN** an order that existed before fee entries were introduced is shown after the update
- **THEN** its total cost and profit are computed with this formula, including its shipping amounts even when its payment method was not cash on delivery
