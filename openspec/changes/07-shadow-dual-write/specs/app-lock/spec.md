## MODIFIED Requirements

### Requirement: One setting controls both locking and authentication

The settings screen SHALL provide a single control that turns ledger protection on or off. While on, the app SHALL replace its visible content with a lock screen whenever it enters the background, and SHALL require authentication before revealing content when it returns to the foreground or launches. The preparing screen and the blocking screens of the data migration SHALL appear without authentication and SHALL show no ledger content other than order counts and order identifiers; while on, an action of a blocking screen that changes which store is primary or clears a store SHALL require authentication first. While off, the app SHALL behave exactly as it did before this capability existed, with no locking and no authentication.

Splitting these into separate controls SHALL NOT be done: locking without authentication lets anyone dismiss the lock screen without proving identity, and authentication without locking leaves content visible on screen until the app happens to launch again, so neither half is meaningful alone.

This capability locks content by replacing it with a lock screen; it does not present a separate window-level obscuring layer, and it does not guarantee that the operating system's multitasking snapshot excludes content captured before the lock screen takes over.

#### Scenario: Protection on locks and authenticates

- **WHEN** protection is on and the user leaves the app and returns
- **THEN** the content was replaced with a lock screen while away and authentication is required before it is revealed

#### Scenario: Protection off changes nothing

- **WHEN** protection is off
- **THEN** the app neither locks its content nor requires authentication at any point

#### Scenario: The setting persists across launches

- **WHEN** protection is on and the app is terminated and launched again
- **THEN** protection is still on and authentication is required before content is revealed

#### Scenario: A blocking screen while protection is on

- **GIVEN** protection is on and the data migration blocks the launch
- **WHEN** the user chooses to continue with the data on this device and authentication fails
- **THEN** no store is changed and the blocking screen stays
