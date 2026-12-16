## ADDED Requirements

### Requirement: A target margin that leaves no share for cost yields no price

The available share SHALL be one minus the target margin minus the sum of the values of all rate entries based on the charged amount. When the available share is zero or below, the screen SHALL NOT compute or present a suggested price, an estimated profit, or an estimated margin, and SHALL instead state that the target margin plus the fees charged on the selling price must stay below one hundred percent. The target margin SHALL NOT otherwise be capped.

Presenting any number in this case would be fabricated, because the formula has no finite result when the available share is zero and a negative result below it.

#### Scenario: Reaching the bound produces an explanation, not a number

- **WHEN** the quote has charged-amount rate entries of 5% and 2% and the user enters a target margin of 93% or more
- **THEN** no suggested price, estimated profit, or estimated margin is shown, and the screen states that the target margin plus the fees charged on the selling price must stay below one hundred percent

#### Scenario: Just below the bound still computes

- **WHEN** the quote has charged-amount rate entries of 5% and 2% and the user enters a target margin of 92%
- **THEN** a suggested price is computed and shown, however large

#### Scenario: Lowering the target restores the figures

- **WHEN** the user reduces the target margin from at or above the bound to below it
- **THEN** the suggested price, estimated profit, and estimated margin are shown again

### Requirement: Quote fees come from the order source and payment method

The quote screen SHALL offer an order source selector and a payment method selector that follow the same rules as the order editor: the payment method SHALL be selectable only after an order source is chosen, and SHALL list only the payment methods the order source accepts. The quote SHALL start with the fee items applied to new orders, SHALL bring in and replace fees when the order source or payment method changes by the same rules as an order, and SHALL let the user change each entry's value, remove an entry, and add a fee item that is not yet on the quote. The quote SHALL offer a domestic shipping input in TWD in addition to its foreign domestic shipping and international shipping inputs. Rate values on the quote SHALL be entered as percentages with two fraction digits, the same as on an order, so that a brought-in rate such as 2.75% is shown and entered exactly. The quote's selectors SHALL NOT offer adding a new order source or payment method, and nothing on the quote screen SHALL be written to storage.

#### Scenario: Selecting a source and payment method brings in their fees

- **GIVEN** the order source 蝦皮 is configured with 平台手續費 0.05 and accepts 信用卡 with 金流手續費 0.02
- **WHEN** the user selects 蝦皮 and then 信用卡 on the quote screen
- **THEN** the quote lists 平台手續費 5% and 金流手續費 2%, and the suggested price reflects them

#### Scenario: The payment method waits for the order source

- **WHEN** the quote screen has no order source selected
- **THEN** the payment method selector cannot be activated

## MODIFIED Requirements

### Requirement: The target margin input means gross margin, and the suggested price follows from it

The quote screen's target input SHALL express a gross margin, and the suggested price SHALL be derived so that the resulting margin equals the entered value. The subtotal SHALL be the item cost plus the foreign domestic shipping, the domestic shipping and the international shipping, plus the amounts of all fixed entries and of all rate entries based on the foreign card payment amount. The suggested price SHALL be the subtotal divided by the available share (one minus the target margin minus the sum of the charged-amount rate values), rounded up to the next multiple of 10. It SHALL NOT be computed as the cost multiplied by one plus the target, and the subtotal SHALL NOT be added to a figure that already contains it.

The estimated profit and margin shown on the same card SHALL treat the suggested price as the charged amount and compute every fee entry with the same calculation and rounding as an order, so that an order created at the suggested price reports the same margin. The margin shown SHALL agree with the entered target apart from the rounding of the suggested price and of the fee entries; no other source of discrepancy is permitted.

#### Scenario: Entered target matches the reported margin

- **WHEN** the user enters a target margin and a cost
- **THEN** the estimated margin shown on the card equals the entered target apart from rounding

##### Example: suggested price by target margin

| Subtotal | Charged-amount rates | Target margin | Suggested price before rounding | Suggested price | Estimated margin shown |
| --- | --- | --- | --- | --- | --- |
| 1000 | none | 0% | 1000 | 1000 | 0% |
| 1000 | none | 30% | 1428.57 | 1430 | 30.1% |
| 1000 | none | 50% | 2000 | 2000 | 50% |
| 1175 | 5% (round up) + 2% | 30% | 1865.08 | 1870 | 30.1% |

#### Scenario: Fixed and foreign-card-based entries enter the subtotal

- **WHEN** the quote has item cost 1000, foreign domestic shipping 0, domestic shipping 60, international shipping 100, 刷卡手續費 1.5% on the foreign card payment, 包材費 30, 平台手續費 5% and 金流手續費 2% and 超商代收 1% on the charged amount, and a target margin of 30%
- **THEN** the subtotal is 1205 and the suggested price is 1205 ÷ 0.62 rounded up to 1950

## REMOVED Requirements

### Requirement: A target margin at or above one hundred percent yields no price

**Reason**: Fees charged on the selling price now reduce the share left for cost, so the bound depends on those fees and is no longer one hundred percent.
**Migration**: Replaced by "A target margin that leaves no share for cost yields no price", which applies the same no-number behavior at the new bound.
