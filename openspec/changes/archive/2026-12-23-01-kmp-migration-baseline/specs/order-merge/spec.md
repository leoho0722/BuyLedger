## MODIFIED Requirements

### Requirement: Merged draft prefill rules

After candidate selection (and the photo step when required), the system SHALL open the new-order edit form prefilled from the primary order (P) and the secondary order (S) as follows:

- Categories: the ordered union of P's then S's categories, without duplicates.
- Campaigns: the ordered union of P's then S's campaign lists, without duplicates.
- Order date: the current date and time at the moment of merging, obtained from the injected clock dependency.
- Customer name, order source, status, currency, payment receipt status: P's values.
- Payment method: when P and S share the same payment method, that value; otherwise, when exactly one of the two payment methods is a cardless method, the cardless one; otherwise P's value. The verification status SHALL follow the order that supplied the payment method. The merged draft SHALL keep this payment method even when P's order source does not accept it.
- Charged amount, cardless deduction amount, cardless supplement amount, item cost, foreign domestic shipping, international shipping, domestic shipping: the per-field sum of P and S.
- Fee entries: aligned by name, P's entries first in P's order followed by the entries only S has. Each merged entry SHALL take its calculation, rate base, rounding mode and origin from P's entry, or from S's when P has none. When both orders have the entry but with a different calculation, rate base or rounding mode, the merged entry SHALL be an unrounded fixed amount equal to the sum of the two computed amounts. A fixed entry's value SHALL be the sum of both values, counting a missing side as 0. A rate entry's value SHALL be the weighted average using each order's own base amount for that entry's rate base as weights, `(valueP × baseP + valueS × baseS) ÷ (baseP + baseS)`, counting a missing side's value as 0, expressed as a percentage and rounded to two decimal places with halves rounded away from zero (the same rounding that a manually entered rate receives), then clamped to [0, 1]. Weighting and rounding SHALL be skipped when they cannot change the rate: when both orders have the entry with the same value, that value SHALL be kept as it is, and when only one of the two base amounts is not 0, the value of the order with that base amount SHALL be kept as it is, counting a missing entry as 0. When both base amounts are 0, the value SHALL be P's value, or S's when P has none. A weighted rate value therefore has at most four decimal places, and a kept value has the decimal places it already had. The result MUST NOT be NaN.
- Items: P's items followed by S's items, contents unchanged.
- Notes: when both are non-empty after trimming, P's notes, a separator line consisting of dashes (`----------`) on its own line, then S's notes; when only one side is non-empty, that side alone without a separator; when both are empty, empty.
- Photos: the photos carried over from the photo step (kept selection when the step ran, otherwise the primary-then-secondary concatenation).

The form SHALL behave as a normal new-order draft afterwards: every prefilled value — including the received amounts, costs, fee entries, and item details — remains editable before saving. The merge computation supplies initial values only.

#### Scenario: Amount fields are summed

- **WHEN** the user merges P (charged 1000, item cost 600, domestic shipping 60) with S (charged 2000, item cost 900, domestic shipping 80)
- **THEN** the prefilled form shows charged 3000, item cost 1500, and domestic shipping 140

#### Scenario: Fee entries merge by name

- **WHEN** the user merges two orders with fee entries
- **THEN** each fee entry is prefilled by the fixed-amount sum or the base-weighted average described above

##### Example: fee entry merge

| Entry | P (base) | S (base) | Prefilled value |
| --- | --- | --- | --- |
| 包材費, fixed | 30 | 30 | 60 |
| 平台手續費, rate on the charged amount | 0.05 (1000) | 0.04 (500) | (50 + 20) ÷ 1500 = 4.666…% → 0.0467 |
| 超商代收, rate on the charged amount | 0.01 (1000) | none (500) | 10 ÷ 1500 = 0.666…% → 0.0067 |
| 刷卡手續費, rate on the foreign card payment | 0.015 (600) | 0.02 (900) | (9 + 18) ÷ 1500 = 0.018 |
| 代收手續費, rate on the charged amount | 0.05 (1000) | 0.03 (2000) | (50 + 60) ÷ 3000 = 3.666…% → 0.0367 |
| 金流手續費, rate on the charged amount | 0.02 (0) | 0.03 (0) | 0.02 (P's value) |
| 海外手續費, rate on the charged amount | 0.03666 (12000) | 0.03666 (8000) | 0.03666 (the same rate) |
| 海外手續費, rate on the charged amount | 0.03666 (1000) | 0.02 (0) | 0.03666 (only P has a base amount) |
| 海外手續費, rate on the charged amount | 0.02 (0) | 0.03666 (1000) | 0.03666 (only S has a base amount) |
| 包材費, fixed for P, rate on the charged amount for S | 30 | 0.02 (500) | fixed 40, unrounded |

#### Scenario: A merged rate is rounded like a manually entered rate

- **GIVEN** P has a rate entry of 0.05 on a charged amount of 1000 and S has the same entry of 0.03 on a charged amount of 2000, with the round-down rounding mode
- **WHEN** the user merges P and S
- **THEN** the prefilled rate is 0.0367 rather than the unrounded quotient 110 ÷ 3000, and the fee amount on the merged charged amount of 3000 is 110

#### Scenario: Merging two orders with the same rate keeps the fee

- **GIVEN** P and S both have a rate entry of 0.03666 on the charged amount, with charged amounts of 12000 and 8000
- **WHEN** the user merges P and S
- **THEN** the prefilled rate is 0.03666 and the fee amount on the merged charged amount of 20000 is 733.2, the sum of the two fees before the merge

#### Scenario: Categories and campaigns take the ordered union

- **WHEN** the user merges P (categories ["beauty"], campaigns ["May-JP"]) with S (categories ["snacks", "beauty"], campaigns ["June-KR"])
- **THEN** the prefilled categories are ["beauty", "snacks"] and the prefilled campaigns are ["May-JP", "June-KR"]

#### Scenario: Notes join with a dash separator line

- **WHEN** both source orders have non-empty notes
- **THEN** the prefilled notes are P's notes, a line of dashes, then S's notes

##### Example: notes composition

| notesP  | notesS  | Prefilled notes              |
| ------- | ------- | ---------------------------- |
| "急件"   | "含贈品" | "急件\n----------\n含贈品"     |
| "急件"   | ""      | "急件"                        |
| ""      | ""      | ""                           |

#### Scenario: Cardless payment method wins on conflict

- **WHEN** P's payment method is not cardless and S's payment method is cardless
- **THEN** the prefilled payment method is S's, and the verification status is prefilled from S

