## MODIFIED Requirements

### Requirement: Add-option flows are preserved across platforms

When adding is allowed, the picker SHALL provide an add control on every platform. Activating it SHALL notify the screen that shows the picker, and that screen SHALL present the add form as `sheet-nested-presentation` defines: a form with a name for an order source, a category or a reconciliation status, and the payment method editor, which collects a name plus the cardless and bank-transfer flags, for a payment method.

Confirming the form SHALL save the option with the collected values. After it was saved, the option SHALL be selected and the add form and the picker SHALL both close, unless the user has left the add form before that, which `order-write-integrity` defines. While it is being saved, and when saving fails, the picker and the add form SHALL keep the input and no option SHALL be selected.

#### Scenario: Add a payment method via the editor sheet

- **WHEN** adding is allowed and the user confirms the payment method editor that was opened from the picker
- **THEN** the payment method is saved with the name, the cardless flag and the bank-transfer flag, it is selected, and the editor and the picker close

#### Scenario: Saving a new option fails

- **GIVEN** the user confirmed a name in the add form of a picker
- **WHEN** saving the option fails
- **THEN** the picker is not dismissed, no option is selected, and the add form still shows the typed name
