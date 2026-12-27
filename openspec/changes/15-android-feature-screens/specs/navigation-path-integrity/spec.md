## MODIFIED Requirements

### Requirement: Only one modal layer is presented at a time

On iOS the interface SHALL NOT present a modal on top of another modal. Where content must be shown from within a presented sheet, it SHALL be pushed onto that sheet's existing navigation stack. A screen SHALL NOT declare two presentation modifiers of the same kind whose states can both become true, because the system silently drops the second.

On Android the forms for orders, order merges and campaigns fill the whole window and are not modals; a picker, a date dialog or the photo viewer that is opened from them SHALL be the only modal above the form. The only modals that MAY be presented on top of another modal on Android are the form that adds an option from its picker, as `sheet-nested-presentation` defines, and a confirmation or a notice that belongs to the presented modal. At most one confirmation or notice of a screen SHALL be shown at a time, and one decision SHALL select which one, because the system would show both.

#### Scenario: Photo viewing is pushed rather than stacked

- **GIVEN** the iOS app
- **WHEN** the user opens photo viewing from within the order edit form
- **THEN** the photo viewer is pushed onto the form's navigation stack, no second modal layer exists, and navigating back returns to the form

#### Scenario: Photo viewing is the only modal above the form on Android

- **GIVEN** the Android app
- **WHEN** the user opens photo viewing from within the order edit form
- **THEN** the photo viewer covers the form as the only modal, and closing it returns to the form

#### Scenario: Unsaved change protection survives photo viewing

- **WHEN** the user has unsaved edits, opens photo viewing, and returns
- **THEN** the unsaved change protection still applies to the form

#### Scenario: Lookup management presents one sheet

- **WHEN** the lookup management screen presents an add or an edit form
- **THEN** exactly one sheet is presented, and its content is determined by a single presentation state rather than by two independent modifiers
