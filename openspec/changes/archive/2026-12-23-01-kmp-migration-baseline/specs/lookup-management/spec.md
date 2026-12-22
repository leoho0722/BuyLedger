## ADDED Requirements

### Requirement: Rates saved from the lookup editors keep two percentage decimals

When the fee item editor or the order source editor saves a rate, the entered percentage SHALL be rounded to two decimal places with halves rounded away from zero before it is divided by 100. This is the same rounding that a rate entered on an order receives, so that the rate shown in the editor is the rate used in the calculation. Whether a rate is within the allowed range SHALL be judged on the rounded rate. A rate that was stored earlier with more decimal places SHALL stay unchanged when the user saves the editor without changing that rate, and SHALL NOT count as an unsaved change. Selecting another payment method for an accepted payment method SHALL NOT count as changing the rates under it. A fixed amount SHALL be saved as entered.

#### Scenario: A rate with three percentage decimals

- **WHEN** the user enters the rate 3.666 percent for a fee item, for an order source's own fee, or for a fee under an accepted payment method, and saves
- **THEN** the stored rate is 0.0367

#### Scenario: Changing the calculation of an entered value to a rate

- **GIVEN** the user adds a fee item and enters 3.666 while the calculation is a fixed amount
- **WHEN** the user changes the calculation to a rate and saves
- **THEN** the stored rate is 0.0367

#### Scenario: A rate stored earlier is not rewritten

- **GIVEN** a stored rate of 0.03666
- **WHEN** the user opens the editor, changes only the name and saves
- **THEN** the stored rate is still 0.03666, and the editor had no unsaved change before the name was changed

#### Scenario: Changing the payment method keeps the rates under it

- **GIVEN** an order source accepts a payment method whose fee has a stored rate of 0.03666
- **WHEN** the user selects another payment method for that entry, leaves the rate as it is and saves
- **THEN** the fee under the newly selected payment method is stored with the rate 0.03666

#### Scenario: A rate that rounds into the allowed range

- **WHEN** the user enters the rate 100.004 percent and saves
- **THEN** the rate is accepted and stored as 1

#### Scenario: A fixed amount keeps its decimals

- **WHEN** the user enters the fixed amount 30.555 and saves
- **THEN** the stored amount is 30.555
