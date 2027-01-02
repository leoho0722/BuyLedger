## ADDED Requirements

### Requirement: A photo whose file is missing is shown as a placeholder

When the file of an order photo is missing on the device or its content does not match the recorded hash, the thumbnails of the order edit form and of the photo selection of an order merge SHALL show a placeholder instead of the photo, and the page of that photo in the photo viewer SHALL show the placeholder with a message that the photo file is missing or damaged on this device. The placeholder SHALL keep the position of the photo, SHALL be counted by the position indicator of the viewer and SHALL have an accessibility label. The order edit form SHALL keep offering to delete the photo. Saving the order, also when other photos were added or deleted, and merging the order SHALL keep a missing photo that the user did not delete.

#### Scenario: Opening the edit form of an order with a missing photo

- **GIVEN** an order with two photos whose second file is missing
- **WHEN** the edit form of the order is shown
- **THEN** the first thumbnail shows the photo and the second thumbnail shows the placeholder

#### Scenario: Viewing a missing photo

- **GIVEN** the same order in the edit form
- **WHEN** the user taps the placeholder
- **THEN** the photo viewer opens at position 2/2 and shows the placeholder with the message

#### Scenario: Adding a photo to an order with a missing photo

- **GIVEN** the same order in the edit form
- **WHEN** the user adds a photo and saves
- **THEN** the order is saved with three photos, and the second one is still missing

#### Scenario: Deleting a missing photo while editing

- **GIVEN** the same order in the edit form
- **WHEN** the user deletes the placeholder and saves
- **THEN** the order has one photo, and that photo is not missing
