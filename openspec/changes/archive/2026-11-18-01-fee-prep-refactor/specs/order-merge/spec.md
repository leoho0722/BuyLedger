## MODIFIED Requirements

### Requirement: Merged draft prefill rules

After candidate selection (and the photo step when required), the system SHALL open the new-order edit form prefilled from the primary order (P) and the secondary order (S) as follows:

- Categories: the ordered union of P's then S's categories, without duplicates.
- Campaigns: the ordered union of P's then S's campaign lists, without duplicates.
- Order date: the current date and time at the moment of merging, obtained from the injected clock dependency.
- Customer name, order source, status, currency, payment receipt status: P's values.
- Payment method: when P and S share the same payment method, that value; otherwise, when exactly one of the two payment methods is a cardless method, the cardless one; otherwise P's value. The verification status SHALL follow the order that supplied the payment method.
- Charged amount, cardless deduction amount, cardless supplement amount, item cost, foreign domestic shipping, international shipping, domestic shipping: the per-field sum of P and S.
- Card, platform, and payment fee rates: per-field weighted average using the two charged amounts as weights — `(rateP × chargedP + rateS × chargedS) ÷ (chargedP + chargedS)` — clamped to [0, 1]; when both charged amounts are 0, P's rate. The result MUST NOT be NaN.
- Items: P's items followed by S's items, contents unchanged.
- Notes: when both are non-empty after trimming, P's notes, a separator line consisting of dashes (`----------`) on its own line, then S's notes; when only one side is non-empty, that side alone without a separator; when both are empty, empty.
- Photos: the photos carried over from the photo step (kept selection when the step ran, otherwise the primary-then-secondary concatenation).

The form SHALL behave as a normal new-order draft afterwards: every prefilled value — including the received amounts, costs, fee rates, and item details — remains editable before saving. The merge computation supplies initial values only.

#### Scenario: Amount fields are summed

- **WHEN** the user merges P (charged 1000, item cost 600, domestic shipping 60) with S (charged 2000, item cost 900, domestic shipping 80)
- **THEN** the prefilled form shows charged 3000, item cost 1500, and domestic shipping 140

#### Scenario: Fee rates use the charged-amount weighted average

- **WHEN** the user merges two orders with differing fee rates
- **THEN** each fee rate is prefilled as the charged-amount weighted average of the two source rates

##### Example: weighted average and degenerate weights

| chargedP | rateP | chargedS | rateS | Prefilled rate          |
| -------- | ----- | -------- | ----- | ----------------------- |
| 1000     | 1.5%  | 2000     | 2%    | (15 + 40) ÷ 3000 ≈ 1.83% |
| 1000     | 1.5%  | 0        | 3%    | 1.5%                    |
| 0        | 1.5%  | 0        | 3%    | 1.5% (P's rate)         |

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
