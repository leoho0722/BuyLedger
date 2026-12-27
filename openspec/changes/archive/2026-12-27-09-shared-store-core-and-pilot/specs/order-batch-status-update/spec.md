## MODIFIED Requirements

### Requirement: Batch status persistence is atomic on Apple

On Apple platforms (iOS and iPadOS) where orders persist to the local store, a batch status update SHALL persist all changed orders in a single save operation rather than one save per order.

Atomicity SHALL extend to the presented state. When the single save fails, none of the selected orders SHALL change in the presented list, so that a batch can never appear partially applied.

The update SHALL change only the status and SHALL keep the other stored content of every order. When one of the selected orders was merged by another write after the user selected it, the whole batch SHALL be rejected. A selected order that no longer exists SHALL be skipped.

#### Scenario: Single persistence for a multi-order batch

- **WHEN** a batch status update changes the status of four orders
- **THEN** all four changed orders are written to the local store in one save operation

#### Scenario: Failed batch changes nothing

- **WHEN** a batch status update is applied to four orders and the save operation fails
- **THEN** all four orders retain their previous status in the presented list and the failure is surfaced

#### Scenario: A selected order was merged in the meantime

- **GIVEN** four selected orders, one of which was merged into another order by another write after the selection
- **WHEN** the user applies the status purchased
- **THEN** no order changes its status, the merged order is shown as merged, and the dialog states that the change was not saved

#### Scenario: A selected order was deleted in the meantime

- **GIVEN** four selected orders, one of which was deleted by another write after the selection
- **WHEN** the user applies the status purchased
- **THEN** the other three orders have the status purchased and no failure is presented
