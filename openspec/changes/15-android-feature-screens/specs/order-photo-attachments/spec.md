## MODIFIED Requirements

### Requirement: View attached photos full screen

Tapping a photo thumbnail outside its delete control SHALL present a photo viewer, showing that photo scaled to fit with rounded corners against the system background on iOS and the background of the app theme on Android, which SHALL adapt to light and dark appearance. On iOS the viewer SHALL be pushed onto the navigation stack of the order edit form, as `navigation-path-integrity` requires, and the back control of that stack SHALL close it. On Android the viewer SHALL cover the whole window, including the title bar of the form, and SHALL have a close button at the leading end of its title bar; the close button and the system back gesture SHALL close only the viewer. The bar of the viewer SHALL show the position indicator (x/n) as its title, which is centered on iOS. The photo area SHALL lie strictly below that bar and SHALL NOT extend behind it, with a uniform margin separating the photo area from the bar and the edges of the viewer. The viewer SHALL support horizontal swiping to navigate between all photos attached to the draft, in their stored order, stopping at the first and the last photo. The viewer SHALL show a position indicator and a control that closes it; closing SHALL return to the edit form without altering the draft. Tapping a thumbnail's delete control SHALL NOT open the viewer.

#### Scenario: Tapping a thumbnail opens the viewer at that photo

- **GIVEN** the draft photos are [A, B, C]
- **WHEN** the user taps the thumbnail of B
- **THEN** the viewer fills the sheet of the form on iOS and the whole window on Android, showing B with indicator 2/3

#### Scenario: Going back closes only the viewer on Android

- **GIVEN** the order edit form of the Android app has the draft photos [A, B, C] and the viewer shows B
- **WHEN** the user performs the system back gesture
- **THEN** the viewer is closed, and the order edit form is still open with its draft unchanged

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

- **WHEN** the user closes the viewer with the back control on iOS, or with the close button on Android
- **THEN** the edit form reappears with the draft photos unchanged

#### Scenario: Delete control does not open the viewer

- **WHEN** the user taps the delete control on a thumbnail
- **THEN** that photo is removed from the draft and no viewer is presented

### Requirement: Saving an order waits for its photos and explains a missing photo

While picked photos are still being processed, the order edit form SHALL show that they are being added and SHALL NOT save, and saving SHALL become available when every picked batch has finished, including a batch in which every item failed. When the form closes before a batch finishes, the staged files of that batch SHALL be deleted. A stored photo that an order still references SHALL NOT stop the save when its file is missing or damaged, as "A photo whose file is missing is shown as a placeholder" requires. When a save fails because no order references a kept photo any more and its file is gone, the order SHALL NOT be stored, and the form SHALL stay open and SHALL state that the photo cannot be used and has to be removed before saving, instead of a general save failure.

#### Scenario: Saving while photos are being added

- **GIVEN** the user picked two batches of photos and neither has finished
- **WHEN** the first batch finishes
- **THEN** the form still cannot be saved, and it can be saved after the second batch finishes, with the photos of both batches

#### Scenario: Cancelling while photos are being added

- **GIVEN** a picked batch is still being processed
- **WHEN** the user cancels the form and the batch finishes afterwards
- **THEN** the staged files of the batch are deleted and no order changes

#### Scenario: The file of a kept photo is missing

- **GIVEN** the edit form of an order with two photos, and since the form was opened another write removed one of them from the order and its file was deleted
- **WHEN** the user removes the other photo and saves
- **THEN** nothing is stored and the form states that a photo cannot be used, and the save succeeds after the user also removes the photo whose file was deleted
