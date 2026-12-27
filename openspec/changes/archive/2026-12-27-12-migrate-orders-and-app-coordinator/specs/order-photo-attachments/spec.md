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

### Requirement: Imported photos are normalized before storage

Each successfully loaded photo SHALL be downscaled so that its longest edge is at most 1600 pixels and re-encoded as JPEG before entering the draft. A picker item that cannot be turned into a stored photo SHALL be skipped without aborting the import of the remaining items. Four outcomes SHALL count as skipped: the transferable load throws, the transferable load yields no data, normalization yields no data, and the normalized photo cannot be written to the staging directory.

The import operation SHALL return the staged files of the normalized photos and the number of skipped items, and SHALL NOT throw. The order edit form SHALL show the user that count when it is greater than zero, as supporting text inside the photo section rather than as a modal alert, and SHALL replace it with the count of the next import when that import finishes. A skipped item SHALL NOT disappear without any indication.

#### Scenario: Oversized photo is downscaled

- **WHEN** the user picks a 4032x3024 photo
- **THEN** the stored photo data is a JPEG whose longest edge is at most 1600 pixels

#### Scenario: Failed items are skipped and reported

- **WHEN** the user picks 3 photos and one of them fails to load
- **THEN** the import returns the staged files of the 2 normalized photos and a skipped count of 1
- **AND** the 2 photos are appended to the draft
- **AND** the photo section shows supporting text stating that 1 photo could not be imported

#### Scenario: Normalization failure counts as skipped

- **WHEN** a picked item loads successfully but cannot be downscaled or re-encoded
- **THEN** that item is counted as skipped
- **AND** the remaining items still enter the draft

#### Scenario: A fully successful import reports nothing

- **WHEN** every picked item loads and normalizes successfully
- **THEN** the photos are appended, the skipped count is zero, and no import failure text is shown

#### Scenario: A later import clears the previous report

- **GIVEN** the photo section shows that a previous import skipped items
- **WHEN** another import finishes
- **THEN** its skipped count replaces the previous one, and no import failure text is shown when it is zero

##### Example: import outcome by picked items

| Picked items | Normalized successfully | Draft gains | Skipped count | Supporting text |
| ------------ | ----------------------- | ----------- | ------------- | --------------- |
| 3 | 3 | 3 photos | 0 | none |
| 3 | 2 | 2 photos | 1 | 1 photo could not be imported |
| 2 | 0 | no photos | 2 | 2 photos could not be imported |




---

### Requirement: Photos persist with the order

Order photos SHALL share the order's lifecycle: deleting the order removes its photos, and reopening the edit form for a persisted order SHALL show its stored photos. Saving an existing order SHALL persist the photo list of the draft only when it differs from the list that the form read; otherwise the save SHALL leave the stored photos untouched. Rebuilding an order during master-data cascade renames SHALL leave the stored photos unchanged.

The edit form SHALL read a persisted order together with the references (hash and size) of its stored photos in one read before the form appears, and SHALL load the content of each photo on demand. A photo whose content is loading or cannot be read SHALL show that state in its own thumbnail and SHALL stay in the draft, and SHALL NOT be treated as a photo that the user removed. A photo that cannot be read SHALL still be removable.

#### Scenario: Photos survive app relaunch

- **WHEN** the user saves an order with 2 photos, terminates the app, relaunches, and reopens the edit form for that order
- **THEN** the form shows the same 2 photos

#### Scenario: Master-data rename keeps photos

- **WHEN** an order source, category, payment method, reconciliation status, or campaign referenced by an order with photos is renamed
- **THEN** the order still has the identical photo data

#### Scenario: Saving before the photo load completes keeps stored photos

- **WHEN** the user opens an order with photos and saves another change while the thumbnails are still loading
- **THEN** the stored photos are unchanged, and no empty photo list is written

#### Scenario: A failed photo load is visible and non-destructive

- **WHEN** the content of a stored photo cannot be read
- **THEN** its thumbnail states that the photo is unavailable, the photo can still be removed, and saving the order without changing the photos leaves the stored photos unchanged

#### Scenario: Editing photos writes the edited set

- **WHEN** the user adds or removes a photo before saving
- **THEN** the stored photos match the edited draft




---

### Requirement: View attached photos full screen

Tapping a photo thumbnail outside its delete control SHALL present a photo viewer, showing that photo scaled to fit with rounded corners against the system background, which SHALL adapt to light and dark appearance. The viewer SHALL be pushed onto the navigation stack of the order edit form, as `navigation-path-integrity` requires, and the back control of that stack SHALL close it. The bar of the viewer SHALL show the position indicator (x/n) as its centered title. The photo area SHALL lie strictly below that bar and SHALL NOT extend behind it, with a uniform margin separating the photo area from the bar and the edges of the viewer. The viewer SHALL support horizontal swiping to navigate between all photos attached to the draft, in their stored order, stopping at the first and the last photo. The viewer SHALL show a position indicator and a control that closes it; closing SHALL return to the edit form without altering the draft. Tapping a thumbnail's delete control SHALL NOT open the viewer.

#### Scenario: Tapping a thumbnail opens the viewer at that photo

- **GIVEN** the draft photos are [A, B, C]
- **WHEN** the user taps the thumbnail of B
- **THEN** the viewer fills the sheet of the form, showing B with indicator 2/3

#### Scenario: Swiping navigates between photos in stored order

- **GIVEN** the viewer is showing B of [A, B, C]
- **WHEN** the user swipes left
- **THEN** the viewer shows C

##### Example: swipe boundaries

| Current photo | Swipe direction | Result | Notes |
| ------------- | --------------- | ------ | ----- |
| B of [A, B, C] | left | C | next photo |
| B of [A, B, C] | right | A | previous photo |
| A of [A, B, C] | right | A | stops at first |
| C of [A, B, C] | left | C | stops at last |

#### Scenario: Closing the viewer preserves the draft

- **WHEN** the user closes the viewer with the back control
- **THEN** the edit form reappears with the draft photos unchanged

#### Scenario: Delete control does not open the viewer

- **WHEN** the user taps the delete control on a thumbnail
- **THEN** that photo is removed from the draft and no viewer is presented



---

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

## REMOVED Requirements

### Requirement: Existing stores migrate with empty photo lists

**Reason**: Every retained schema version already stores order photos, so no retained migration adds the photo list to orders that lack it.
**Migration**: Every retained schema version already has the photos attribute, so no retained migration adds it. Photos stored at any retained version are preserved as required by `schema-migration-plan` ("Data preservation across retained migrations"), and a store below the floor follows "Removing pre-floor schema versions is a one-way operation" in the same capability.
