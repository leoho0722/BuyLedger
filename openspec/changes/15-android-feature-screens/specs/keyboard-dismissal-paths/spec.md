## MODIFIED Requirements

### Requirement: Keyboard dismissal does not intercept touches globally

Keyboard dismissal SHALL NOT be implemented by attaching a gesture at the window level and excluding the touches that must not trigger it. Such an implementation requires enumerating every interface that must be excluded, which cannot account for interfaces the system introduces later, and whose failure is silent.

Dismissal SHALL instead be provided by the per-screen paths named above. Attaching dismissal to a screen's background layer is a rejected approach: testing showed that Form, List, and ScrollView consume blank-area touches and do not forward them, so a background layer never receives the tap. The implementation SHALL NOT depend on matching non-public type names. The two scenarios below in which a touch must not dismiss the keyboard are each asserted by a regression test, so that a regression here becomes visible rather than silent. A review of a change to keyboard dismissal SHALL confirm that no window-level gesture and no gesture on a background layer was added, because such a gesture is what would break those two scenarios.

On Android a control that opens a picker or a date dialog above the form SHALL clear the focus when it opens it, because the picker covers the form. A control that chooses, adds or removes a row of the form, or that makes the fields read-only while the form is saved, MAY clear the focus as well. In each case the focus is cleared by the action of that control and not by a gesture on the window or on the background of the screen.

#### Scenario: System text menu does not dismiss the keyboard

- **WHEN** the user selects text and taps an item in the system text menu, such as paste
- **THEN** the keyboard remains presented and the menu action is performed

#### Scenario: Interactive controls are unaffected

- **WHEN** the user taps a button, toggle, or picker while a keyboard is presented, and the control is not one that clears the focus by its own action, such as opening a picker screen, saving or closing the form, or removing the focused field, and the control is not one of the controls of the Android app that clear the focus by their own action
- **THEN** that control performs its normal action and the keyboard remains presented

#### Scenario: Opening a date dialog on Android hides the keyboard

- **GIVEN** the user is typing the name in the campaign edit form of the Android app
- **WHEN** the user taps the open date
- **THEN** the date dialog opens, the keyboard is hidden, and the typed name is kept

#### Scenario: No non-public identifier matching remains

- **WHEN** the codebase is inspected for keyboard dismissal logic
- **THEN** no window-level gesture and no matching against non-public type names remain

#### Scenario: No background-layer dismissal remains

- **WHEN** the codebase is inspected for keyboard dismissal logic
- **THEN** no dismissal gesture is attached to a screen's background layer
