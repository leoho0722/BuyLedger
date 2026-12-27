## MODIFIED Requirements

### Requirement: Alerts are not used to host forms

An alert SHALL be reserved for information requiring an immediate decision. Data entry SHALL be presented in a sheet containing a form, with explicit cancel and confirm actions, or on Android also in a form that fills the whole window with the same actions. A form that is opened from inside a sheet on iOS SHALL be pushed onto the navigation stack of that sheet, and its Back control takes the place of the cancel action. An alert SHALL NOT contain a text field together with explanatory body text, because at large text sizes such an alert approaches requiring scrolling and because the pattern silently drops non-text controls.

The only exception is a dialog of the Android app that adds an option which has nothing but a name from a picker of the order editor, as `sheet-nested-presentation` defines. It SHALL contain exactly one text field, one explanation and the actions to add and to cancel. Its content SHALL scroll when it does not fit, and it SHALL stay open with its input when the option was not saved. An option with further fields, such as a payment method, SHALL use a form.

#### Scenario: Adding a lookup item uses a form sheet

- **WHEN** the user chooses to add a lookup item on its management screen
- **THEN** a sheet containing a form is presented, with cancel and save actions

#### Scenario: Renaming a lookup item uses a form sheet

- **WHEN** the user chooses to rename a lookup item
- **THEN** a sheet containing a form is presented, prefilled with the current name

#### Scenario: Adding an option with only a name from the order editor

- **GIVEN** the picker of the order editor for an order source, a category or a reconciliation status is open
- **WHEN** the user chooses to add an option
- **THEN** a form with one name field is pushed on iOS, and on Android a dialog with one name field, one explanation, an add action and a cancel action is presented
