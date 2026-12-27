## MODIFIED Requirements

### Requirement: Long forms manage focus order

A form with many input fields SHALL manage focus so that fields can be traversed in visual order, and the focus state SHALL be held on the platform, as required by the `keyboard-dismissal-paths` requirement "Focus state placement follows the existing project convention". Opening a blank order SHALL focus the first field. Focus SHALL be cleared when the form is dismissed so that reopening it does not restore a stale focus.

#### Scenario: New order focuses the first field

- **WHEN** the user opens the order edit form for a new order
- **THEN** the first input field receives focus

#### Scenario: Focus does not persist across presentations

- **WHEN** the user dismisses the order edit form while a field is focused, then opens the form again
- **THEN** focus is not restored to the previously focused field

#### Scenario: Focus follows visual order

- **WHEN** the user advances focus from a field using an external keyboard
- **THEN** focus moves to the next field in visual order

### Requirement: Numeric entry keeps its parsing and write-back behavior

Changing how a numeric field manages focus SHALL NOT change which text it accepts, how it rounds or limits fraction digits, or when the parsed value is written back to the state of the screen. Text that the field's number format cannot parse SHALL leave the bound value unchanged, except that empty text SHALL restore the value bound when focus arrived if this focus has already written a value. Gaining or losing focus without typing SHALL NOT write to the bound value. When editing ends, the field SHALL show the bound value in the field's format, and a bound value changed from outside the field SHALL replace the field's text.

#### Scenario: Fraction digits follow the field's format

- **GIVEN** a numeric field with its existing number format
- **WHEN** the field holds the given text and editing ends
- **THEN** the bound value and the shown text match the example table

##### Example: Parsing outcomes stay the same

| Field | Starting value | Text when editing ends | Bound value after editing ends | Field shows after editing ends | Notes |
| ----- | -------------- | ---------------------- | ------------------------------ | ------------------------------ | ----- |
| Charged amount (whole numbers) | 0 | 1000 | 1000 | 1000 | the shown 0 was cleared on focus |
| Quote principal (up to two fraction digits) | 0 | 22.8 | 22.8 | 22.8 | decimal entry allowed |
| Monthly goal (whole numbers) | 80000 | abc | 80000 | 80000 | unparsable text keeps the previous value |
| Monthly goal (whole numbers) | 80000 | empty text | 80000 | 80000 | left without typing |
| Charged amount (whole numbers) | 0 | empty text | 0 | 0 | left without typing |
| Order rate fee entry percentage (two fraction digits) | 0 | 12.345 | 12.35 | 12.35 | midpoint rounds away from zero |

#### Scenario: Emptying typed text restores the value from focus

- **GIVEN** an order edit form with no unsaved change whose charged amount field shows 2500
- **WHEN** the user focuses the field, types 1, deletes it, dismisses the keyboard, and taps cancel
- **THEN** the field shows 2500 after the keyboard is dismissed and the form closes without a discard confirmation

#### Scenario: Typing updates dependent results before editing ends

- **GIVEN** a quote whose principal field shows the default value 0 and is focused with the keyboard showing
- **WHEN** the user types 1000 without dismissing the keyboard
- **THEN** the suggested price shows $30 while the keyboard is still showing

#### Scenario: Focusing without typing keeps the form unmodified

- **GIVEN** an order edit form with no unsaved change
- **WHEN** the user focuses the charged amount field, dismisses the keyboard without typing, and taps cancel
- **THEN** the form closes without a discard confirmation

#### Scenario: An outside value change replaces the field text

- **GIVEN** an exchange amount field showing 150000
- **WHEN** the user taps a preset amount button
- **THEN** the field shows the preset amount
