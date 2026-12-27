## ADDED Requirements

### Requirement: An order write based on outdated content is not stored and is explained

An order form SHALL be saved on top of the content it was opened with, also when the orders were read again in the meantime, and a form that was opened for an existing order SHALL always be saved as an update of that order. When a write is rejected because the stored order differs from what the user saw, the app SHALL store nothing, SHALL show the current stored order in the list and the detail, SHALL read the orders again, and SHALL present the existing dialog for a failed operation with a text that states that the order was updated elsewhere and that this change was not saved. When the order no longer exists, the app SHALL remove it from the list, SHALL close its detail, and the text SHALL state that the order no longer exists and that this change was not saved. A rejected merge SHALL first be rolled back in the presented state. The app SHALL NOT create a new order from the rejected content.

#### Scenario: Saving a form after the order changed elsewhere

- **GIVEN** an open form of order `A0001`, after which the category of `A0001` was changed to `Food` by another write
- **WHEN** the user changes the notes and saves
- **THEN** the dialog states that the order was updated elsewhere and that the change was not saved, and `A0001` shows the category `Food` and its previous notes

#### Scenario: The orders were read again while the form was open

- **GIVEN** the same form and change, and an order list that already shows the category `Food`
- **WHEN** the user saves the form
- **THEN** the save is still rejected, because the form was opened with the earlier content

#### Scenario: Saving a form after the order was deleted

- **GIVEN** an open form of order `A0001` that was opened from its detail, after which `A0001` was deleted by another write
- **WHEN** the user saves the form
- **THEN** no order is created, the detail closes, the list does not contain `A0001`, and the dialog states that the order no longer exists

#### Scenario: A merge source changed before the merge was saved

- **GIVEN** a merge form for the orders `A0001` and `A0002`, after which the charged amount of `A0002` changed
- **WHEN** the user saves the merge
- **THEN** no merged order appears, both sources show their current stored content, and the dialog states that the change was not saved

## MODIFIED Requirements

### Requirement: Order write paths update presented state only after persistence resolves

Every order write path SHALL update the presented state only after the persistence operation succeeds. This covers changing a single order's status, applying a batch status change, changing a receipt status, deleting an order, and saving an edited order. Optimistic mutation followed by an error message SHALL NOT be used on any of these paths, because it leaves the presented ledger disagreeing with the stored ledger until the next cold launch.

**Exception:** Saving an edited order that merges one or more source orders into a new order (a non-empty merge source set) is a deliberate, pre-existing exception to this rule. A merge write couples two mutations that must succeed or fail together — inserting the new merged order and marking each source order as merged — so the presented state applies both optimistically. When the single persistence call fails or is rejected, the presented state SHALL remove the merged order and restore only its source orders, and SHALL keep every other order as it is, so that a change that arrived in the meantime is not undone. This exception SHALL NOT be extended to any other order write path.

#### Scenario: Merge is a deliberate exception to write-then-update ordering

- **WHEN** the user saves an edited order with a non-empty merge source set and persistence fails
- **THEN** the merged order disappears from the presented state and its source orders show their content from before the merge, unlike every other write path where the mutation is never applied until persistence succeeds

#### Scenario: Another order changes while a merge is being saved

- **GIVEN** a merge of the orders `A0001` and `A0002` that waits for persistence
- **WHEN** order `A0003` changes and the merge then fails
- **THEN** `A0001` and `A0002` show their content from before the merge, and `A0003` shows its change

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
