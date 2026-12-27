## MODIFIED Requirements

### Requirement: Selecting and adding a reconciliation status during order editing

The reconciliation status row SHALL open a picker listing the reconciliation status master data and SHALL let the user select one. The picker SHALL provide an add control that opens a form collecting a single name, as `option-picker` defines. Confirming the add SHALL add the name to the reconciliation status master data and apply it to the current order. When the master data is empty, the picker SHALL show the configured empty state and the row SHALL show a placeholder rather than a value.

#### Scenario: Select an existing reconciliation status

- **WHEN** the user opens the picker and taps a reconciliation status row
- **THEN** that status becomes the order's draft reconciliation status and the picker dismisses

#### Scenario: Add a reconciliation status from the picker

- **WHEN** the user taps the add control, enters a non-empty trimmed name in the form, and confirms
- **THEN** the name is added to the reconciliation status master data and applied to the current order

#### Scenario: Empty master data shows an empty state

- **WHEN** the picker is presented and no reconciliation statuses exist
- **THEN** the picker shows the configured empty title and description and the row shows a placeholder
