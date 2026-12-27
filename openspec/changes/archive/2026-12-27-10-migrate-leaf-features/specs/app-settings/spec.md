## MODIFIED Requirements

### Requirement: Settings writes preserve the order of edits

Edits to a persisted preference SHALL be written one at a time in the order the user made them, so that the last value the user entered is the value that remains stored. Leaving the settings screen SHALL NOT drop an edit that has already been made.

#### Scenario: Rapid edits keep the last value

- **WHEN** the user types a new monthly goal one digit at a time
- **THEN** the stored goal after the last keystroke equals the value shown in the field

##### Example: three keystrokes

- **GIVEN** the stored monthly goal is 0
- **WHEN** the field receives 1, 12, and 120 in that order
- **THEN** three writes happen in that order and the stored goal is 120
