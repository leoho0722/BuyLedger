## ADDED Requirements

### Requirement: Protection stays on when the device has no screen lock

Protection depends on the screen lock of the device. When protection is on and the device has no screen lock, because the user removed it or moved to a new device without one, the app SHALL stay locked, SHALL state that a screen lock has to be set in the system settings first, and SHALL NOT turn protection off or reveal content on its own. The same explanation SHALL be shown when an action of a blocking screen requires authentication. Once a screen lock exists, authentication SHALL be available again without restarting the app.

#### Scenario: Protection stays on without a device screen lock

- **GIVEN** protection is on and the device has no screen lock
- **WHEN** the user tries to unlock the app
- **THEN** the content stays hidden, protection stays on, and the lock screen states that a screen lock has to be set first

#### Scenario: Setting a screen lock unlocks after returning

- **GIVEN** the lock screen states that the device has no screen lock
- **WHEN** the user sets a screen lock in the system settings, returns to the app and authenticates
- **THEN** the content is revealed and the explanation is gone

## MODIFIED Requirements

### Requirement: One setting controls both locking and authentication

The settings screen SHALL provide a single control that turns ledger protection on or off. While on, the app SHALL replace its visible content with a lock screen whenever it enters the background, and SHALL require authentication before revealing content when it returns to the foreground or launches. The preparing screen and the blocking screens of the data migration SHALL appear without authentication and SHALL show no ledger content other than order counts and order identifiers, with one exception: the recovery screen for a retired SwiftData store states until when the data of that store is complete, so while on it SHALL stay behind the lock screen until the user has authenticated. While on, an action of a blocking screen that changes which store is primary, clears a store or moves a store aside SHALL require authentication first, including moving the SwiftData store aside after its content could not be read or its backup could not be written. Retrying SHALL NOT require it. Continuing with an empty database on the persistence failure screen SHALL NOT require it either: that screen appears only when SwiftData is waiting for import and cannot be opened, so no content that can be read becomes invisible. While off, the app SHALL behave exactly as it did before this capability existed, with no locking and no authentication.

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
- **WHEN** the user chooses to continue with the data on this device, or to continue with an empty database because the backup of SwiftData cannot be written, and authentication fails
- **THEN** no store is changed, no file is moved and the blocking screen stays

#### Scenario: Continuing with an empty database while protection is on

- **GIVEN** protection is on and the persistence failure screen is shown because SwiftData is waiting for import and cannot be opened
- **WHEN** the user confirms continuing with an empty database
- **THEN** the files are moved aside without asking for authentication
