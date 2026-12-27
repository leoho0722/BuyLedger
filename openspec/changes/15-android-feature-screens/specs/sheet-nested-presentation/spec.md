## MODIFIED Requirements

### Requirement: Present in-sheet pickers via push navigation

On iOS, when a picker or sub-editor is opened from within an already-presented sheet, it SHALL be presented by pushing onto the host sheet's navigation stack (gaining a system Back control) rather than by stacking a second sheet on top. This applies to the order editor's selection pickers (order source, category, payment method, reconciliation status, currency, campaign). Only one such picker SHALL be pushed at a time, and its Back control SHALL return to the parent form with no change to the selectable options or the selection outcome. Pushing and popping a picker SHALL NOT change how the host sheet closes: after returning from a pushed picker, the editor's Cancel and Save controls SHALL close the sheet exactly as they do when no picker was opened. The campaign editor's reminder time is on iOS instead edited inline in the form (see its scenario) — no separate presentation at all, which trivially avoids stacking a second sheet.

On Android the order editor and the campaign editor are forms that fill the whole window and not sheets. A selection picker that is opened from them SHALL be presented as one sheet above the form, and a date or a time, including the campaign editor's reminder time, SHALL be picked in a dialog above the form. Only one of these pickers SHALL be open at a time, and closing it without a selection SHALL return to the form with no change.

#### Scenario: Selecting from the order editor pushes instead of stacking a sheet

- **GIVEN** the iOS app
- **WHEN** the user taps a selection picker row inside the order editor sheet
- **THEN** the picker is pushed onto the same navigation stack with a Back control, and no second sheet is stacked over the editor

#### Scenario: Back returns to the editor form

- **GIVEN** the iOS app
- **WHEN** a pushed picker is showing and the user taps Back
- **THEN** the picker is popped and the editor form is shown, with any completed selection already applied

#### Scenario: Cancel closes the order editor after returning from a picker

- **GIVEN** a new order editor sheet of the iOS app with no unsaved changes
- **WHEN** the user opens the order source picker, taps Back without selecting, and then taps Cancel
- **THEN** the order editor sheet closes and the orders list is shown

#### Scenario: Save closes the order editor after selecting through pickers

- **GIVEN** a new order editor sheet of the iOS app
- **WHEN** the user enters a customer name, selects an order source and a category through their pushed pickers, and taps Save
- **THEN** the order is saved, the order editor sheet closes, and the new order appears in the orders list

#### Scenario: Reminder time is edited inline in the campaign editor

- **GIVEN** the iOS app
- **WHEN** the user enables the reminder toggle in the campaign editor sheet
- **THEN** the reminder date and time appear as an inline DatePicker row within the form (identical to the open/close date rows, opening the system's native calendar/time popover on tap), with no separate sheet, push, or dialog presented

#### Scenario: Selecting from the order editor on Android

- **GIVEN** the order edit form of the Android app is open and the user opened the order source picker
- **WHEN** the user selects an order source
- **THEN** the picker, which was the only sheet above the form, is closed, and the form shows the selected order source

#### Scenario: The reminder time is picked in a dialog on Android

- **GIVEN** the campaign edit form of the Android app is open with the reminder turned on, and the user opened the time dialog of the reminder
- **WHEN** the user picks a time and confirms
- **THEN** the dialog is closed, and the form shows the picked time

---

### Requirement: Add-new sub-editors avoid a third stacked sheet

On iOS, when the user adds a new item from within a picker that is itself presented inside an editing sheet, which applies to an order source, a category, a payment method and a reconciliation status in the order editor, the add form SHALL be pushed onto the current navigation stack rather than presented as an additional sheet or as an alert, so the presentation never exceeds one sheet plus in-sheet navigation. After the new item was saved, the add form and the picker SHALL both close, and the order editor SHALL show the new item as the selected one. While the item is being saved, and when saving fails, the add form SHALL keep its input, and a failure SHALL be explained in the form. The Back control of the add form SHALL return to the picker and discard the input without asking. When the user goes back while the item is being saved, the write SHALL end as `order-write-integrity` defines, and the add form SHALL NOT be pushed again on its own. None of these steps SHALL close the host editing sheet.

On Android, where the order editor fills the whole window, the form that adds an item SHALL be presented above the picker that it was opened from: a sheet for a payment method, and a dialog with one name field for an item that has only a name. After the new item was saved it SHALL be selected, and the add form and the picker SHALL both close, so that the order editor is shown. While the item is being saved, and when saving fails, the add form SHALL stay open with its input, and a failure SHALL be explained in it. Cancelling the add form SHALL return to the picker, and none of these steps SHALL close the order editor.

#### Scenario: Adding a payment method pushes rather than stacking a third sheet

- **GIVEN** the iOS app
- **WHEN** the user taps "add payment method" from within the order editor's payment method picker
- **THEN** the add-payment-method editor is pushed onto the current navigation stack, and at no point are three sheets stacked

#### Scenario: Submitting a new option selects it and shows the order editor

- **GIVEN** a new order editor sheet of the iOS app with a picker pushed and the add form pushed above it
- **WHEN** the user enters a name, submits the form and saving succeeds
- **THEN** the add form and the picker are popped, and the order editor is still presented with the new option selected

#### Scenario: Adding an option fails

- **GIVEN** the user typed a name in the add form of a picker in the order editor of the iOS app
- **WHEN** the user submits it and saving fails
- **THEN** the add form stays open with the typed name and states that the option was not added, and the order editor is still presented below it

#### Scenario: Going back from the add form discards the input

- **GIVEN** the user typed a name in the add form of a picker in the order editor of the iOS app and has not submitted it
- **WHEN** the user taps Back
- **THEN** the picker is shown without a question, no option was added, and opening the add form again shows an empty name

#### Scenario: Adding an option on Android selects it

- **GIVEN** the order edit form of the Android app with a picker open that allows adding
- **WHEN** the user adds an option and saving it succeeds
- **THEN** the add form and the picker are closed, and the order edit form shows the new option as the selected one

#### Scenario: Adding an option on Android fails

- **GIVEN** the user typed a name in the add form of a picker on Android
- **WHEN** the user submits it and saving fails
- **THEN** the add form stays open with the typed name and states that the option was not added, and the order edit form is still open below the picker

---

### Requirement: Present media viewers as full-screen modals

Read-only media viewers opened from within an editing form SHALL NOT be presented as a second sheet stacked on the editor. On iOS the order editor's photo viewer SHALL be pushed onto the navigation stack of the editor sheet, as `navigation-path-integrity` requires, so that no second modal exists. On Android, where the order editor fills the whole window, the photo viewer SHALL be presented as a full-screen modal above it.

#### Scenario: Photo viewer opens without a second sheet on iOS

- **WHEN** the user taps a photo thumbnail inside the order editor sheet of the iOS app
- **THEN** the photo viewer is pushed onto the navigation stack of the sheet, not presented as a second sheet stacked on the editor, and its back control returns to the editor

#### Scenario: Photo viewer opens as a full-screen modal on Android

- **WHEN** the user taps a photo thumbnail inside the order edit form of the Android app
- **THEN** the photo viewer is presented as a full-screen modal, not as a second sheet stacked on the editor, and its close control returns to the editor

---

### Requirement: Multi-step sheets use Back on subsequent steps

On iOS, when a sheet presents a multi-step flow, steps after the first SHALL be pushed onto the sheet's navigation stack so they carry the system Back control (in place of Cancel) with native push/pop animation, rather than swapping content in place. On Android the merge flow is one form that fills the whole window; a step after the first SHALL replace the content of that form and SHALL show a back button in place of the close button, and the back button and the system back gesture SHALL return to the previous step. On both platforms Cancel, Done, and Back SHALL NOT all appear together on one step.

#### Scenario: Merge photo-selection step is pushed with a system Back control

- **GIVEN** the iOS app
- **WHEN** the merge flow advances to the "choose which photos to keep" step
- **THEN** the step is pushed onto the sheet's navigation stack with the system Back control (not Cancel) that, when tapped, animates back to candidate selection and clears the in-progress photo selection, while the trailing control remains "continue"

#### Scenario: Going back from the photo selection on Android

- **GIVEN** the merge flow of the Android app shows the "choose which photos to keep" step
- **WHEN** the user performs the system back gesture
- **THEN** the candidate selection is shown again at the position where the user left the list, and the merge form stays open
