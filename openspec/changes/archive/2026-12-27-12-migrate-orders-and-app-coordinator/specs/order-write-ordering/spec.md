## MODIFIED Requirements

### Requirement: An order write based on outdated content is not stored and is explained

An order form SHALL be saved on top of the content it was opened with, also when the orders were read again in the meantime, and a form that was opened for an existing order SHALL always be saved as an update of that order. An order form SHALL close only after its write has succeeded. When a write is rejected because the stored order differs from what the user saw, the app SHALL store nothing and SHALL show the current stored order in the list and the detail.

When the rejected write is the save of a form, the form SHALL stay open with the input and the newly picked photos, SHALL state that the order was updated elsewhere and that this change was not saved, and SHALL list every field in which the stored order differs from the content the form was opened with, showing the stored value and the entered value of each. The items, the fees and the photos SHALL each count as one field. The user SHALL be able to continue on the current content, which keeps the fields that the user changed, takes the stored value of every other field and stores nothing until the user saves again, or to discard the changes, which closes the form. The app SHALL NOT offer to overwrite the stored order without this step.

Continuing on the current content has two exceptions. When the stored order was merged elsewhere, the form SHALL take the merged status even when the user changed the status, because the order would otherwise be counted together with the merged order. When the combined content has a payment method that its order source does not accept, and the stored order does not hold that same combination, the form SHALL clear the payment method together with its fees and SHALL require a new selection before it can be saved.

When the order no longer exists, the form SHALL state that the order no longer exists and that this change was not saved, and SHALL offer only to close; the app SHALL then remove the order from the list and close its detail. When a source order of a merge changed or no longer exists, the form SHALL state that the source orders were updated and that the merge was not saved, and SHALL close so that the user selects the orders again. The app SHALL NOT create a new order from the rejected content.

When a status change, a batch status change or a receipt status change is rejected because an order was merged elsewhere, the app SHALL state that the change was not saved, and SHALL NOT open the conflict presentation, because there is no input to keep.

#### Scenario: Continuing on the current content

- **GIVEN** an open form of order `A0001` in which the user changed the notes, after which the category of `A0001` was changed to `Food` by another write
- **WHEN** the user saves, continues on the current content and saves again
- **THEN** the first save stores nothing and the form lists the category with its stored and entered values, and after the second save `A0001` has the category `Food` and the new notes

#### Scenario: Continuing after the order was merged elsewhere

- **GIVEN** an open form of order `A0001` in which the user changed the notes and the status, after which `A0001` was merged into another order in a second window
- **WHEN** the user saves and continues on the current content
- **THEN** the form keeps the new notes and holds the merged status

#### Scenario: The current order source does not accept the chosen payment method

- **GIVEN** an open form in which the user changed only the payment method to bank transfer, after which another write changed the order source to one that does not accept bank transfer
- **WHEN** the user saves and continues on the current content
- **THEN** the form has no payment method and none of its fees, and it cannot be saved until the user selects a payment method that the order source accepts

#### Scenario: Both sides changed the same field

- **GIVEN** an open form of order `A0001` in which the user changed the charged amount to `1200`, after which another write changed it to `1100`
- **WHEN** the user saves and continues on the current content
- **THEN** the form shows `1200`, and `A0001` keeps `1100` until the user saves again

#### Scenario: The orders were read again while the form was open

- **GIVEN** the form of the first scenario, and an order list that already shows the category `Food`
- **WHEN** the user saves the form
- **THEN** the save is still rejected, because the form was opened with the earlier content

#### Scenario: Discarding the changes

- **GIVEN** a form that shows a conflict and holds one newly picked photo
- **WHEN** the user discards the changes
- **THEN** the form closes, the stored order is unchanged, and the staged file of the photo is deleted

#### Scenario: Two windows replace the photos of one order

- **GIVEN** the same order is open in the edit forms of two windows, and the first window has saved another photo
- **WHEN** the second window saves a different photo
- **THEN** the save is rejected, the photo saved by the first window is still stored, and the second form lists the photos as a field that differs

#### Scenario: Saving a form after the order was deleted

- **GIVEN** an open form of order `A0001` that was opened from its detail, after which `A0001` was deleted by another write
- **WHEN** the user saves the form
- **THEN** no order is created, the form states that the order no longer exists, and after it is closed the detail is closed and the list does not contain `A0001`

#### Scenario: A merge source changed before the merge was saved

- **GIVEN** a merge form for the orders `A0001` and `A0002`, after which the charged amount of `A0002` changed
- **WHEN** the user saves the merge
- **THEN** no merged order appears, both sources show their current stored content, and the user is told that the merge was not saved

#### Scenario: Changing the status of an order that was merged in another window

- **GIVEN** a window that shows order `A0001` as confirmed, after which another window merged it into a new order
- **WHEN** the user sets `A0001` to purchased in the first window
- **THEN** nothing is stored, the first window shows `A0001` as merged, and it states that the change was not saved

### Requirement: Order write paths update presented state only after persistence resolves

Every order write path SHALL update the presented state only after the persistence operation succeeds. This covers changing a single order's status, applying a batch status change, changing a receipt status, deleting an order, saving an edited order, and saving a merge. Optimistic mutation followed by an error message SHALL NOT be used on any of these paths, because it leaves the presented ledger disagreeing with the stored ledger until the next cold launch.

Saving a merge couples two mutations that must succeed or fail together: inserting the merged order and marking each source order as merged. Both SHALL be stored in one write, and the presented state SHALL show both once that write has succeeded and neither before.

#### Scenario: A failed merge leaves the source orders untouched

- **WHEN** the user saves the merge of two orders and persistence fails
- **THEN** the list shows both source orders with their content from before the merge and no merged order, the confirmation form stays open, and the failure is shown

#### Scenario: Another order changes while a merge is being saved

- **GIVEN** a merge of the orders `A0001` and `A0002` that waits for persistence
- **WHEN** order `A0003` changes and the merge then fails
- **THEN** `A0001` and `A0002` show their content from before the merge, no merged order appears, and `A0003` shows its change

#### Scenario: Failed single status change leaves the order untouched

- **WHEN** the user changes an order's status and persistence fails
- **THEN** the order retains its previous status in the list and no partial change is visible

#### Scenario: Failed receipt status change leaves the order untouched

- **WHEN** the user changes an order's receipt status and persistence fails
- **THEN** the order retains its previous receipt status in the list

#### Scenario: Failed save leaves the order untouched

- **WHEN** the user saves an edited order and persistence fails
- **THEN** the order retains its previous values in the list

#### Scenario: Presented ledger survives a relaunch unchanged

- **WHEN** any write path fails and the orders are subsequently reloaded from storage
- **THEN** the reloaded list is identical to what was presented immediately after the failure

#### Scenario: Successful write updates the list

- **WHEN** any write path succeeds
- **THEN** the list reflects the new values
