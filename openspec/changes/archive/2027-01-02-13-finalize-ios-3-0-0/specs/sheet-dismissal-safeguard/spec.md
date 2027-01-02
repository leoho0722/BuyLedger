## ADDED Requirements

### Requirement: An open add-option page keeps the order editor on screen

While the page or dialog that adds an option from the order editor is open, the order editor SHALL NOT be dismissed by an interactive swipe, whether or not a name has been entered, because the page belongs to the editor and swiping would close both at once. The editor itself SHALL NOT become dirty by opening that page. Once the page is closed and no added option is still being written, the editor SHALL follow its own dirty state again.

#### Scenario: Swiping down while an option is being added

- **WHEN** the user has opened an order editor without modifying it, opens the add-option page and swipes down
- **THEN** neither the page nor the order editor closes, and the editor is still not dirty

#### Scenario: The add-option page is closed without adding

- **WHEN** the user goes back from the add-option page of an unmodified order editor and then swipes down
- **THEN** the order editor closes without a confirmation
