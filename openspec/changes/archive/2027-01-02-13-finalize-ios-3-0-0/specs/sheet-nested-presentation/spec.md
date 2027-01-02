## MODIFIED Requirements

### Requirement: Add-new sub-editors avoid a third stacked sheet

When the user adds a new item from within a picker that is itself presented inside an editing sheet, which applies to an order source, a category, a payment method and a reconciliation status in the order editor, the add form SHALL be pushed onto the current navigation stack rather than presented as an additional sheet or as an alert, so the presentation never exceeds one sheet plus in-sheet navigation. After the new item was saved, the add form and the picker SHALL both close, and the order editor SHALL show the new item as the selected one. While the item is being saved, and when saving fails, the add form SHALL keep its input, and a failure SHALL be explained in the form. The Back control of the add form SHALL return to the picker and discard the input without asking. When the user goes back while the item is being saved, the write SHALL end as `order-write-integrity` defines, and the add form SHALL NOT be pushed again on its own. None of these steps SHALL close the host editing sheet.

#### Scenario: Adding a payment method pushes rather than stacking a third sheet

- **WHEN** the user taps "add payment method" from within the order editor's payment method picker
- **THEN** the add-payment-method editor is pushed onto the current navigation stack, and at no point are three sheets stacked

#### Scenario: Submitting a new option selects it and shows the order editor

- **GIVEN** a new order editor sheet with a picker pushed and the add form pushed above it
- **WHEN** the user enters a name, submits the form and saving succeeds
- **THEN** the add form and the picker are popped, and the order editor is still presented with the new option selected

#### Scenario: Adding an option fails

- **GIVEN** the user typed a name in the add form of a picker in the order editor
- **WHEN** the user submits it and saving fails
- **THEN** the add form stays open with the typed name and states that the option was not added, and the order editor is still presented below it

#### Scenario: Going back from the add form discards the input

- **GIVEN** the user typed a name in the add form of a picker in the order editor and has not submitted it
- **WHEN** the user taps Back
- **THEN** the picker is shown without a question, no option was added, and opening the add form again shows an empty name
