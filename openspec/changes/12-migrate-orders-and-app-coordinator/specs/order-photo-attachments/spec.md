## MODIFIED Requirements

### Requirement: Attach photos to an order via the native photo picker

The order edit form SHALL provide an order-photos section that opens the system PhotosPicker in multiple-selection mode filtered to images. An order SHALL hold at most 5 photos. The picker SHALL limit selection to the remaining capacity (5 minus the photos already attached), and the order edit form SHALL enforce the cap by truncating any imported batch that would exceed 5, regardless of what the picker returns.

#### Scenario: Adding photos within capacity

- **WHEN** the user picks 3 photos while the draft has 0 photos
- **THEN** the draft contains 3 photos, appended in selection order

#### Scenario: Cap is enforced at 5 photos

- **WHEN** an import would push the photo count past 5
- **THEN** photos are appended in order only up to the cap and the excess is discarded

##### Example: boundary cases for the photo cap

| Existing photos | Imported batch | Resulting photos | Notes |
| --------------- | -------------- | ---------------- | ----- |
| 0 | 5 | 5 | full batch accepted |
| 3 | 4 | 5 (3 existing + first 2 imported) | excess discarded |
| 5 | 1 | 5 (unchanged) | already full |

#### Scenario: Add control unavailable when full

- **WHEN** the draft already has 5 photos
- **THEN** the add-photos control is not available until a photo is deleted

## ADDED Requirements

### Requirement: Saving an order waits for its photos and explains a missing photo

While picked photos are still being processed, the order edit form SHALL show that they are being added and SHALL NOT save, and saving SHALL become available when every picked batch has finished, including a batch in which every item failed. When the form closes before a batch finishes, the staged files of that batch SHALL be deleted. When a save fails because the file of a stored photo that the order keeps is missing or damaged, the order SHALL NOT be stored, and the form SHALL stay open and SHALL state that the photo cannot be used and has to be removed before saving, instead of a general save failure.

#### Scenario: Saving while photos are being added

- **GIVEN** the user picked two batches of photos and neither has finished
- **WHEN** the first batch finishes
- **THEN** the form still cannot be saved, and it can be saved after the second batch finishes, with the photos of both batches

#### Scenario: Cancelling while photos are being added

- **GIVEN** a picked batch is still being processed
- **WHEN** the user cancels the form and the batch finishes afterwards
- **THEN** the staged files of the batch are deleted and no order changes

#### Scenario: The file of a kept photo is missing

- **GIVEN** an order with two photos, of which one stored file no longer exists
- **WHEN** the user removes the other photo and saves
- **THEN** nothing is stored and the form states that a photo cannot be used, and the save succeeds after the user removes that photo
