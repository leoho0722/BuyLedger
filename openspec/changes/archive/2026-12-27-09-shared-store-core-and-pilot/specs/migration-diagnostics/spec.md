## MODIFIED Requirements

### Requirement: The user can start a new check after automatic retries stop

When the state is needs attention, the status screen SHALL offer a re-check action that sends a re-check request to the migration engine. The re-check SHALL reset the consecutive failure count, run the import preconditions and, when they hold, a new import. While a blocking screen is shown, the re-check SHALL instead be the retry defined by `primary-store-switch`, which keeps the counts until it has ended, and the compare action SHALL be disabled. The status screen SHALL show the in-progress state while it runs, SHALL hold no migration rule of its own, and SHALL read its state only from the migration engine.

#### Scenario: Re-checking after three failures

- **GIVEN** automatic retries stopped after three failures
- **WHEN** the user taps the re-check action
- **THEN** the state changes to in progress and a new import attempt starts

#### Scenario: Tapping re-check repeatedly

- **GIVEN** a re-check in progress
- **WHEN** the user taps the re-check action again
- **THEN** no second import runs at the same time

#### Scenario: Re-checking from the blocking screen

- **GIVEN** the blocking screen of a build whose constant selects the shared database, after three failed imports, and the migration status screen opened from it
- **WHEN** the user taps the re-check action
- **THEN** the retry runs once, the failure count is not reset before it has ended, and the compare action is disabled
