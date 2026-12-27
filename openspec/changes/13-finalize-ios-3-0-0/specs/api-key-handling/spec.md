## ADDED Requirements

### Requirement: A user-supplied AI summary key takes precedence over the issued credential

The app SHALL let the user save their own API key for the AI summary provider and clear it again. A saved key SHALL be stored only in the platform's secure credential storage, under the identifier that the AI summary provider catalog gives for that provider. It SHALL leave the device only through that storage's own sync, backup or restore mechanisms, where any copy kept in the cloud SHALL be end-to-end encrypted, and through the summary requests to that provider, and SHALL NOT be sent to the BuyLedger backend. Its value SHALL NOT appear in preferences, the ledger database, other app files, logs, or the state or outputs of a shared store. A key being typed SHALL stay in the platform's view state until the user saves it; saving SHALL send it to the settings store once, inside the save intent and wrapped in a type that prints a masked value, and the store SHALL NOT keep it after handling that intent.

While a saved key exists, AI summary requests SHALL use it, SHALL send it in the API key header of the provider, and SHALL NOT request a credential from the backend; after the user clears it, AI summary requests SHALL use the issued credential again. A saved key SHALL be used even when the backend no longer issues credentials to this version of the app or its model menu no longer contains the provider. When the AI provider reports the saved key as invalid or denies it permission, the sheet SHALL show the authentication failure together with a statement that the user's own key was rejected and where to replace or clear it, the saved key SHALL stay stored, and the app SHALL NOT repeat the request with an issued credential.

Reading, saving and clearing the saved key SHALL report failures as results. When the saved key cannot be read, the app SHALL log the failure category without the key and SHALL use the issued credential. A failed save or clear SHALL be shown to the user and SHALL leave the previous key in effect. The app SHALL NOT display the value of any key; the settings page SHALL show only whether the AI summary uses the user's own key or the access that BuyLedger provides, and SHALL NOT contact the backend to find out. Only the AI summary SHALL accept a user-supplied key.

#### Scenario: A saved key is used for the summary

- **GIVEN** the backend can issue a credential
- **WHEN** the user saves their own key and requests an AI summary
- **THEN** the summary request carries the user's key in the API key header of the provider and no `Authorization` header, and the backend receives no credential request

#### Scenario: Clearing the saved key returns to the issued credential

- **WHEN** the user clears their saved key and requests an AI summary
- **THEN** the summary request carries the credential that the backend issued

#### Scenario: The provider rejects the user's key

- **GIVEN** the user saved a key that the AI provider reports as invalid
- **WHEN** the user opens the AI summary
- **THEN** the sheet shows the authentication failure and names the user's own key as the cause after one summary request, the backend receives no credential request, and the saved key is unchanged

#### Scenario: The provider denies permission to the user's key

- **GIVEN** the user saved a genuine key that lacks the permission for the selected model
- **WHEN** the user opens the AI summary
- **THEN** the sheet shows the authentication failure and names the user's own key as the cause after one summary request, and the backend receives no credential request

#### Scenario: The backend cannot be reached and a key is saved

- **GIVEN** the user saved their own key and the stored model menu is older than 24 hours
- **WHEN** the user opens the AI summary and the backend does not answer
- **THEN** the summary is requested with the user's key at most five seconds later

#### Scenario: The backend no longer serves this app version and a key is saved

- **GIVEN** the user saved their own key and never chose a model
- **WHEN** the user opens the AI summary and the menu of the backend contains only the provider `example-provider`
- **THEN** the summary is requested from the AI provider with the user's key and the built-in default model of the app

#### Scenario: The saved key cannot be read

- **GIVEN** the user saved their own key
- **WHEN** the user opens the AI summary and the secure credential storage reports a failure while reading it
- **THEN** the summary request carries the issued credential, and the failure category is logged without a key

#### Scenario: The saved value is never shown

- **WHEN** the user returns to the settings screen after saving a key
- **THEN** the AI summary section states that the user's own key is in use, and the key entry field is empty

#### Scenario: A failed save keeps the entry

- **GIVEN** the secure credential storage reports a failure when saving
- **WHEN** the user saves a key
- **THEN** the entry sheet stays open with the typed key, an error is shown, and the AI summary section still states the previous key source

#### Scenario: The key stays out of shared state

- **WHEN** the user saves a key and the settings store's tests record its states and outputs and print the save intent
- **THEN** no recorded state or output contains the key value, and the printed save intent shows the masked value

#### Scenario: The saved key syncs through iCloud Keychain on iOS

- **WHEN** the user saves a key on iOS
- **THEN** the key is a Keychain item marked synchronizable with accessibility `kSecAttrAccessibleAfterFirstUnlock`, and neither UserDefaults nor any file in the app container contains the key value

#### Scenario: Clearing on iOS removes the synced key

- **GIVEN** the user saved their own key
- **WHEN** the user confirms clearing their key on iOS
- **THEN** the synchronizable Keychain item is deleted, and the confirmation states beforehand that the key is removed from every device that syncs the user's iCloud Keychain

#### Scenario: Blank input is not saved

- **WHEN** the user enters only whitespace in the key entry field
- **THEN** the save action is unavailable and no key is stored

### Requirement: A release is submitted for review only while the precondition for issued credentials holds

Before a release is submitted for review in a public store, the developer SHALL confirm that the precondition of "Issuing a provider credential is an accepted risk with its precondition" holds for the production backend, and the date of that confirmation SHALL be recorded in the change that publishes the release. The confirmation SHALL cover every condition that the precondition refers to, and SHALL be made from the current settings at the AI provider instead of the record of an earlier confirmation. When one condition does not hold, the release SHALL NOT be submitted for review.

#### Scenario: The spending limit is missing before submission

- **GIVEN** the provider workspace of the production backend has no monthly spending limit
- **WHEN** the developer prepares to submit a release for review
- **THEN** the release is not submitted until the limit and the notification are configured and the date of the confirmation is recorded

#### Scenario: A model group outside the menu became usable

- **GIVEN** the provider workspace of the production backend has a monthly spending limit and a spending notification, and the rate limit of a model group without a model of the menu is above zero
- **WHEN** the developer prepares to submit a release for review
- **THEN** the release is not submitted until that rate limit is zero and the date of the confirmation is recorded
