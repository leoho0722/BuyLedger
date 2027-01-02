## MODIFIED Requirements

### Requirement: One setting controls both locking and authentication

The settings screen SHALL provide a single control that turns ledger protection on or off. While on, the app SHALL replace its visible content with a lock screen whenever it enters the background, and SHALL require authentication before revealing content when it returns to the foreground or launches. The preparing screen and the screen for a ledger that cannot be used SHALL appear without authentication and SHALL show no ledger content. While on, moving the ledger aside and starting with an empty ledger SHALL require authentication first. Retrying SHALL NOT require it. While off, the app SHALL behave exactly as it did before this capability existed, with no locking and no authentication.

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

#### Scenario: Moving the ledger aside while protection is on

- **GIVEN** protection is on and the ledger cannot be used
- **WHEN** the user confirms moving the ledger aside and authentication fails
- **THEN** no file is moved and the blocking screen stays

#### Scenario: Starting with an empty ledger while protection is on

- **GIVEN** protection is on and the ledger is missing
- **WHEN** the user confirms to start with an empty ledger and authentication fails
- **THEN** no ledger is created and the blocking screen stays

#### Scenario: Retrying while protection is on

- **GIVEN** protection is on and the ledger could not be opened
- **WHEN** the user retries
- **THEN** the ledger is opened without authentication first, and the lock screen is shown before any ledger content
