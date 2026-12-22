## MODIFIED Requirements

### Requirement: A fee entry's amount follows its calculation, base and rounding

The amount of a fee entry SHALL be its value for a fixed amount entry, and its base amount multiplied by its value for a rate entry, where the base amount is the order's foreign card payment amount or its charged amount according to the entry's rate base. The entry's rounding mode SHALL then be applied to that result. A rounding mode that produces a whole number SHALL first round the result to ten decimal places with halves rounded away from zero, so that a base amount whose decimal expansion does not terminate gives the same fee as its exact value; an unrounded amount SHALL be kept as it is. Every surface that computes the amount of a fee entry SHALL use this one calculation, so that no two surfaces compute a different amount for the same entry.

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

#### Scenario: A base amount that does not terminate

- **GIVEN** a foreign card payment amount of 200 ÷ 3 and a fee entry with the rate 0.015 on it, so that the exact fee is 1
- **WHEN** the fee amount is computed with round up, round half up and round down
- **THEN** the amount is 1 in each of the three modes
