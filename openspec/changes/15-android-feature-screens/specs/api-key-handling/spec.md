## MODIFIED Requirements

### Requirement: A user-supplied AI summary key takes precedence over the issued credential

The app SHALL let the user save their own API key for the AI summary provider and clear it again. A saved key SHALL be stored only in the platform's secure credential storage, under the identifier that the AI summary provider catalog gives for that provider. It SHALL leave the device only through that storage's own sync, backup or restore mechanisms, where any copy kept in the cloud SHALL be end-to-end encrypted, and through the summary requests to that provider, and SHALL NOT be sent to the BuyLedger backend. Its value SHALL NOT appear in preferences, the ledger database, other app files, logs, or the state or outputs of a shared store. A key being typed SHALL stay in the platform's view state until the user saves it, and SHALL NOT be kept in a saved view state that survives the end of the app process; saving SHALL send it to the settings store once, inside the save intent and wrapped in a type that prints a masked value, and the store SHALL NOT keep it after handling that intent.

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

#### Scenario: The saved key is kept in Block Store on Android

- **WHEN** the user saves a key on Android
- **THEN** the key is stored in Block Store under the identifier of the provider, its cloud backup is enabled only when Block Store reports that end-to-end encryption is available, and neither the app preferences nor any app file contains the key value

#### Scenario: Block Store is unavailable on Android

- **WHEN** Block Store cannot be used on the device
- **THEN** reading reports no saved key, the AI summary uses the issued credential when the backend issues one, and saving a key shows a failure without storing the key anywhere else

#### Scenario: A typed key after the app process ended on Android

- **GIVEN** the user typed a key in the entry sheet without saving
- **WHEN** the app process is ended by the system and the user returns to the app
- **THEN** the typed key is not shown anywhere and was not written to the saved view state

### Requirement: An issued provider credential stays in the memory of the app

The app SHALL request the credential of the AI provider from the backend with a key pair that it generates for that request, and SHALL keep the private key and the opened credential only in the memory of the process. The app SHALL NOT write an issued credential to the secure credential storage of the platform, preferences, the ledger database or any other file, because it ends within an hour and a stored copy would only add a place from which it can be read. The credential SHALL NOT appear in logs, or in the state or outputs of a shared store. This holds on every platform.

#### Scenario: The app is relaunched

- **GIVEN** the app received a credential ten minutes ago
- **WHEN** the app is terminated and launched again, and the user opens the AI summary
- **THEN** the app requests a credential from the backend

#### Scenario: Searching the device for the credential

- **WHEN** the app has received a credential and produced a summary
- **THEN** no Keychain item, no user default and no file in the app container contains the credential

#### Scenario: Searching an Android device for the credential

- **WHEN** the Android app has received a credential and produced a summary
- **THEN** no file in the data directory of the app contains the credential, including the preferences, the ledger database and the directory that is excluded from backup

#### Scenario: Opening the shared sample

- **WHEN** the iOS tests and the Android tests load the private key of the sealed sample in `shared/backend-contract/`, each with the library that its app uses
- **THEN** the public key that each derives, written as the app writes it into a request, equals the public key in that file, and opening the sealed content yields the plaintext stated in the file

## ADDED Requirements

### Requirement: A Google Play build of the Android app contains no provider credential

No Gradle property, generated build field, resource or bundled file of the Android app SHALL contain a key of the exchange rate provider or of an AI provider. Before a bundle is uploaded to a Google Play track, a check SHALL search the unpacked bundle for text that has the prefix of an Anthropic credential. When the check finds such text, it SHALL fail and SHALL name the file without printing the value, and the bundle SHALL NOT be uploaded.

#### Scenario: Inspecting a bundle for Google Play

- **WHEN** the bundle that was built for a Google Play track is unpacked and searched for the prefix of an Anthropic credential
- **THEN** no file contains it

#### Scenario: A key was added to the app by mistake

- **GIVEN** a string resource contains text with the prefix of an Anthropic credential
- **WHEN** the check runs on the bundle
- **THEN** it fails, names the file that contains the text, and prints no part of the value
