## ADDED Requirements

### Requirement: Margin ratios are rounded to ten decimal places

Every decimal margin ratio that a formula derives by dividing profit by revenue SHALL be rounded to ten decimal places with halves rounded away from zero before it is returned: the order margin, the campaign margin and the monthly margin of the overview. The quote's estimated margin percentage SHALL be derived from the rounded order margin. A margin that the formula defines without a division, namely the margin `0` of zero revenue, SHALL keep its existing value. The rounding SHALL apply only to ratios; amounts SHALL keep their existing rounding rules.

#### Scenario: A margin with a non-terminating quotient

- **GIVEN** an order whose profit is 137 and whose revenue is 1290
- **WHEN** its summary is computed
- **THEN** its margin is `0.1062015504`

#### Scenario: A margin that terminates within ten places

- **GIVEN** a campaign whose profit is 300 and whose revenue is 1200
- **WHEN** its summary is computed
- **THEN** its margin is `0.25`
