## MODIFIED Requirements

### Requirement: Merged draft prefill rules

After candidate selection (and the photo step when required), the system SHALL open the new-order edit form prefilled from the primary order (P) and the secondary order (S) as follows:

- Categories: the ordered union of P's then S's categories, without duplicates.
- Campaigns: the ordered union of P's then S's campaign lists, without duplicates.
- Order date: the current date and time at the moment of merging, obtained from the injected clock dependency.
- Customer name, order source, status, currency, payment receipt status: P's values.
- Payment method: when P and S share the same payment method, that value; otherwise, when exactly one of the two payment methods is a cardless method, the cardless one; otherwise P's value. The verification status SHALL follow the order that supplied the payment method. The merged draft SHALL keep this payment method even when P's order source does not accept it.
- Charged amount, cardless deduction amount, cardless supplement amount, item cost, foreign domestic shipping, international shipping, domestic shipping: the per-field sum of P and S.
- Fee entries: aligned by name, P's entries first in P's order followed by the entries only S has. Each merged entry SHALL take its calculation, rate base, rounding mode and origin from P's entry, or from S's when P has none. When both orders have the entry but with a different calculation, rate base or rounding mode, the merged entry SHALL be an unrounded fixed amount equal to the sum of the two computed amounts. A fixed entry's value SHALL be the sum of both values, counting a missing side as 0. A rate entry's value SHALL be the weighted average using each order's own base amount for that entry's rate base as weights, `(valueP × baseP + valueS × baseS) ÷ (baseP + baseS)`, counting a missing side's value as 0, clamped to [0, 1]; when both base amounts are 0, P's value, or S's when P has none. The result MUST NOT be NaN.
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
| 平台手續費, rate on the charged amount | 0.05 (1000) | 0.04 (500) | (50 + 20) ÷ 1500 ≈ 0.0467 |
| 超商代收, rate on the charged amount | 0.01 (1000) | none (500) | 10 ÷ 1500 ≈ 0.0067 |
| 刷卡手續費, rate on the foreign card payment | 0.015 (600) | 0.02 (900) | (9 + 18) ÷ 1500 = 0.018 |
| 金流手續費, rate on the charged amount | 0.02 (0) | 0.03 (0) | 0.02 (P's value) |
| 包材費, fixed for P, rate on the charged amount for S | 30 | 0.02 (500) | fixed 40, unrounded |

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
