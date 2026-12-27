## MODIFIED Requirements

### Requirement: The attestation provider follows the build configuration

A Release build of the iOS app SHALL obtain App Check tokens with App Attest, and a release build of the Android app SHALL obtain them with Play Integrity. A Debug build SHALL use the debug provider of App Check, because App Attest does not work in a simulator and Play Integrity recognises only an app that Google Play installed. The Android build variant that exists only to test the shrunk code SHALL use the debug provider too, and SHALL contain the settings of the test environment only when the build asks for them, because its automated tests clear the data of the app and would register a new debug token each time. A Release build SHALL NOT contain a way to select the debug provider, and a debug token SHALL NOT be stored in the repository, in a build setting or in the application bundle. On iOS the provider SHALL be installed before Firebase is initialised. On Android App Check SHALL use a Firebase app of its own, which the app SHALL create only when it needs the first token and which SHALL be separate from the Firebase app of the telemetry SDKs, so that the features that need the backend work whether or not the user allowed the collection of records. The app SHALL install the provider before it requests that token. A unit test or UI test launch SHALL initialise neither Firebase nor App Check.

On a device that does not pass the attestation of its platform, the features that need the backend SHALL show their failure state, and every other feature SHALL keep working.

#### Scenario: A release build on a supported iPhone

- **WHEN** a Release build that was installed through TestFlight requests exchange rates
- **THEN** the token comes from App Attest and the production backend accepts it

#### Scenario: A debug build in a simulator

- **GIVEN** the debug token of the simulator is registered in the Firebase console
- **WHEN** a Debug build requests exchange rates
- **THEN** the token comes from the debug provider and the test backend accepts it

#### Scenario: A Google Play build on an Android phone

- **WHEN** a release build that was installed from a Google Play track requests exchange rates
- **THEN** the token comes from Play Integrity and the production backend accepts it

#### Scenario: A debug build in an Android emulator

- **GIVEN** the debug token of the emulator is registered in the Firebase console
- **WHEN** a debug build requests exchange rates
- **THEN** the token comes from the debug provider and the test backend accepts it

#### Scenario: An Android app that Google Play did not install

- **WHEN** a release build that was installed from a file requests exchange rates
- **THEN** the exchange rate screen shows its message for a failed app verification, and orders, campaigns and statistics keep working

#### Scenario: The Android app is started and only the ledger is used

- **GIVEN** the user has not allowed the collection of records
- **WHEN** the Android app is started and only orders and campaigns are used while the currency list is still current
- **THEN** Firebase is not initialised

#### Scenario: A user who declined the collection reads exchange rates

- **GIVEN** the user of the Android app declined the collection of records
- **WHEN** the app creates its Firebase app to request exchange rates
- **THEN** only the Firebase app of App Check exists, and the one of the telemetry SDKs does not

#### Scenario: A UI test launch

- **WHEN** the app launches in UI test mode
- **THEN** Firebase and App Check are not initialised and no attestation request is sent

### Requirement: The backend host is a build setting of each configuration

The app SHALL read the host name of the backend from a setting that the build inserts for the configuration: the test environment for Debug and the production environment for Release. The setting SHALL contain only a host name and SHALL come from a file that is excluded from version control. On iOS the setting SHALL be an entry of the information property list that comes from the configuration file, and the committed template SHALL contain an obvious placeholder. On Android the setting and the identifiers of the Firebase app SHALL be generated build fields that come from Gradle properties outside the repository, and a release build SHALL also generate from the same property the App ID resource that the telemetry SDKs read. When the host is missing or contains a character that is not allowed in a host name, requests SHALL fail with a transport failure without being sent, the features that need the backend SHALL show their failure state, and the ledger SHALL keep working. The upload script SHALL refuse to package a Release build whose host is missing. The command that builds the Android app for a Google Play track SHALL fail when the production host or an identifier of the Firebase app is missing, and SHALL name the missing property without printing a value. Builds of the Android app for development and continuous integration SHALL succeed without these properties.

#### Scenario: A fresh clone without a configured host

- **WHEN** the app is built with the committed template and launched
- **THEN** orders, campaigns and statistics work, and the exchange rate screen shows its failure state

#### Scenario: Packaging without a production host

- **WHEN** the upload script runs and the Release configuration has no backend host
- **THEN** it exits with a failure that names the setting, and no archive is created

#### Scenario: Building for Google Play without the production host

- **GIVEN** the Gradle property of the production host is not set
- **WHEN** the Google Play build command runs
- **THEN** the build fails and names the missing property

#### Scenario: Building the Android app in continuous integration

- **GIVEN** none of the Gradle properties for the backend and Firebase is set
- **WHEN** the continuous integration builds the Android app
- **THEN** the build succeeds

### Requirement: Responses of a later backend stay readable

An installed app keeps calling a backend that has been extended since its release. The app SHALL therefore ignore a field that it does not know at any level of a backend response, and SHALL ignore an AI provider of the model menu that it does not support. This holds on every platform, whatever the default of its decoding library is.

The tests of every platform SHALL read every response sample in `shared/backend-contract/` and the version of that sample in `shared/backend-contract/future/`, and SHALL obtain the same result from both.

#### Scenario: The backend adds fields and a provider

- **WHEN** the tests read the exchange rates, the currency list, the model menu and the credential response from the samples and from their `future/` versions
- **THEN** both give the same result and no failure

#### Scenario: The Android decoder rejects unknown fields

- **WHEN** the setting that lets the Android network module ignore unknown fields is removed
- **THEN** its tests fail for the samples in `future/`

#### Scenario: The published contract changes

- **WHEN** a sample in `shared/backend-contract/` changes in a way the apps cannot decode
- **THEN** the iOS unit tests and the tests of the Android network module fail
