## ADDED Requirements

### Requirement: UI test launches do not use the backend

In UI test mode the app SHALL replace the backend client, the source of App Check tokens, the issued credential and the model menu with doubles that stay in the memory of the process. A UI test launch SHALL NOT send a request to App Check, to the backend or to the AI provider. The doubles SHALL provide a fixed credential that is an obvious placeholder and the menu with the models `claude-haiku-5-5`, `claude-sonnet-5-6` and `claude-opus-5-6`, whose default model is `claude-sonnet-5-6`. A launch argument SHALL select the case in which no menu has ever been received.

#### Scenario: Opening the AI summary in a UI test

- **WHEN** the app launches in UI test mode and the test opens the AI summary sheet
- **THEN** the sheet shows the summary of the test double, and no network request is sent

#### Scenario: The menu is unavailable

- **WHEN** the app launches in UI test mode with the argument for a menu that has never been received and the test opens the settings page
- **THEN** the AI summary section shows the model in use and the unavailable state with a retry action
