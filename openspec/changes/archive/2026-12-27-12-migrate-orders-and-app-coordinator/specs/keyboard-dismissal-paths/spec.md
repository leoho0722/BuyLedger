## MODIFIED Requirements

### Requirement: Focus state placement follows the existing project convention

The focused field SHALL be held on the platform, by the view that shows the field or by the platform object that hosts the store of the screen, so that the focus survives when the view is created again. It SHALL NOT be held by a shared store. A shared store SHALL NOT receive an intent that only reports a change of focus. A reusable component that communicates with its caller through closures SHALL hold its focus state locally or receive it from the hosting view.

#### Scenario: A screen backed by a shared store holds focus in its view

- **WHEN** an editing screen backed by a shared store declares its focused field
- **THEN** the view or the platform host of the store holds the field, and neither the state nor the intents of the shared store mention focus

#### Scenario: Closure-based component holds focus locally

- **WHEN** a reusable picker or editor component that communicates through closures declares its focus state
- **THEN** the state resides in the component itself

### Requirement: Keyboard dismissal does not intercept touches globally

Keyboard dismissal SHALL NOT be implemented by attaching a gesture at the window level and excluding the touches that must not trigger it. Such an implementation requires enumerating every interface that must be excluded, which cannot account for interfaces the system introduces later, and whose failure is silent.

Dismissal SHALL instead be provided by the per-screen paths named above. Attaching dismissal to a screen's background layer is a rejected approach: testing showed that Form, List, and ScrollView consume blank-area touches and do not forward them, so a background layer never receives the tap. The implementation SHALL NOT depend on matching non-public type names. The two scenarios below in which a touch must not dismiss the keyboard are each asserted by a regression test, so that a regression here becomes visible rather than silent. A review of a change to keyboard dismissal SHALL confirm that no window-level gesture and no gesture on a background layer was added, because such a gesture is what would break those two scenarios.

#### Scenario: System text menu does not dismiss the keyboard

- **WHEN** the user selects text and taps an item in the system text menu, such as paste
- **THEN** the keyboard remains presented and the menu action is performed

#### Scenario: Interactive controls are unaffected

- **WHEN** the user taps a button, toggle, or picker while a keyboard is presented, and the control is not one that clears the focus by its own action, such as opening a picker screen, saving or closing the form, or removing the focused field
- **THEN** that control performs its normal action and the keyboard remains presented

#### Scenario: No non-public identifier matching remains

- **WHEN** the codebase is inspected for keyboard dismissal logic
- **THEN** no window-level gesture and no matching against non-public type names remain

#### Scenario: No background-layer dismissal remains

- **WHEN** the codebase is inspected for keyboard dismissal logic
- **THEN** no dismissal gesture is attached to a screen's background layer




---
