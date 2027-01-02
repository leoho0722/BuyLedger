## MODIFIED Requirements

### Requirement: Credentials travel in headers, not in the URL

A request SHALL carry its credential in a request header. A credential SHALL NOT appear in a URL path or query string, because URLs are recorded by the system's network logging, retained by intermediaries, and are more likely to be copied out when reporting a problem. This holds regardless of who can obtain the product, because the leak path is the URL itself rather than the binary. An App Check token and the credential of an AI provider, whether an access token or an API key, are both credentials in this sense.

#### Scenario: A backend request carries its token in a header

- **WHEN** a request is made to the BuyLedger backend
- **THEN** the App Check token is sent as a request header and the request URL contains no credential

#### Scenario: A summary request carries the provider credential in a header

- **WHEN** a summary is requested from the AI provider
- **THEN** the credential is sent as a request header and the request URL contains no credential

#### Scenario: No request path embeds a credential

- **WHEN** the request construction sites are inspected
- **THEN** none interpolates a credential into a URL path or query string

## REMOVED Requirements

### Requirement: An embedded credential is recorded as an accepted risk with its precondition

**Reason**: No provider credential ships inside the product any more; the backend issues a short-lived credential of the AI provider at runtime and keeps the exchange rate key to itself.

**Migration**: "The product contains no provider credential" replaces the embedding, and "Issuing a provider credential is an accepted risk with its precondition" records the risk that remains.

## ADDED Requirements

### Requirement: The product contains no provider credential

The built product SHALL NOT contain a key of the exchange rate provider or of an AI provider, in its executable, its information property list or any bundled file, and the build settings SHALL NOT define one. The only backend setting in the product SHALL be the host name of the backend. The upload script SHALL refuse to package a build while the local configuration still defines a provider key, and SHALL inspect the archive before it uploads: an information property list entry with the name of a former provider key, or text that has the prefix of an Anthropic credential, SHALL stop the upload.

#### Scenario: Inspecting a release archive

- **WHEN** the application bundle and the packaging log of a release are searched for the provider keys
- **THEN** neither key is found

#### Scenario: The local configuration still contains an old key

- **GIVEN** the configuration file of the developer still defines `ANTHROPIC_API_KEY`
- **WHEN** the upload script runs
- **THEN** it exits with a failure that names the setting without printing its value, and no archive is created

### Requirement: An issued provider credential stays in the memory of the app

The app SHALL request the credential of the AI provider from the backend with a key pair that it generates for that request, and SHALL keep the private key and the opened credential only in the memory of the process. The app SHALL NOT write an issued credential to the secure credential storage of the platform, preferences, the ledger database or any other file, because it ends within an hour and a stored copy would only add a place from which it can be read. The credential SHALL NOT appear in logs, or in the state or outputs of a shared store.

#### Scenario: The app is relaunched

- **GIVEN** the app received a credential ten minutes ago
- **WHEN** the app is terminated and launched again, and the user opens the AI summary
- **THEN** the app requests a credential from the backend

#### Scenario: Searching the device for the credential

- **WHEN** the app has received a credential and produced a summary
- **THEN** no Keychain item, no user default and no file in the app container contains the credential

#### Scenario: Opening the shared sample

- **WHEN** the iOS tests load the private key of the sealed sample in `shared/backend-contract/` with the library that the app uses
- **THEN** the public key that they derive, written as the app writes it into a request, equals the public key in that file, and opening the sealed content yields the plaintext stated in the file

### Requirement: An issued provider credential is used only until it ends

The app SHALL request a credential only when the user asks for a summary and no usable credential is in memory. It SHALL keep the credential together with its type and the moment at which it ends: `expiresAfter` seconds after the moment at which it sent the request. A credential in memory SHALL be usable while at least 60 seconds remain, and SHALL NOT be usable when the moment of the request lies in the future, because the clock of the device was changed. A credential that has just been received SHALL be used for the summary that waits for it.

When no usable credential is in memory and none can be obtained within 20 seconds, the sheet SHALL show the failure. A credential that arrives after those 20 seconds SHALL be kept for the next summary.

The app SHALL send a credential with the type `access_token` as a bearer token in the `Authorization` header, and a credential with the type `api_key` in the API key header of the provider. When the backend answers with any other type, the app SHALL treat the AI summary as no longer offered to this version of the app and SHALL NOT keep the credential. The tests of the app SHALL read the three credential samples of `shared/backend-contract/` and their `future/` versions.

Requests for a credential that overlap SHALL share one request to the backend. That request and the keeping of its result SHALL NOT depend on the screen that started them: closing one summary SHALL end only its own waiting.

When the AI provider rejects an issued credential as invalid, the app SHALL discard it and SHALL request a credential once. When the new credential differs from the rejected one, the app SHALL keep it and SHALL repeat the summary request once with it. When the backend returns the rejected credential again, the app SHALL NOT keep it and SHALL show the authentication failure. When the AI provider rejects the new credential as well, the app SHALL discard it, SHALL NOT request another one for that summary, and SHALL show the authentication failure.

A permission failure SHALL NOT start another request, because it states that the credential is genuine and lacks a right, and the backend would issue a credential of the same workspace. The app SHALL then keep the credential and SHALL show the authentication failure.

#### Scenario: The backend cannot be reached and a usable credential is in memory

- **GIVEN** the credential in memory lasts another ten minutes, and the stored menu of the models is less than 24 hours old
- **WHEN** the user opens the AI summary and the backend cannot be reached
- **THEN** the summary is requested at once with the credential in memory

#### Scenario: The provider ended the credential early

- **GIVEN** the AI provider no longer accepts the credential in memory, and the backend issues a new one
- **WHEN** the user opens the AI summary
- **THEN** the summary is produced with the new credential and the user sees no failure

#### Scenario: The backend still issues the rejected credential

- **GIVEN** the AI provider rejects the credential in memory and the backend still issues the same one
- **WHEN** the user opens the AI summary
- **THEN** the sheet shows the authentication failure after one summary request and one credential request, and the next summary requests a credential again

#### Scenario: The provider rejects the new credential as well

- **GIVEN** the AI provider rejects the credential in memory, the backend issues a different one, and the AI provider rejects that one too
- **WHEN** the user opens the AI summary
- **THEN** the sheet shows the authentication failure after two summary requests and one credential request, and the next summary requests a credential again

#### Scenario: The backend issues an API key

- **WHEN** the app reads the sample of a response whose `credentialType` is `api_key`
- **THEN** the next summary request carries the credential in the API key header of the provider and no `Authorization` header

#### Scenario: The backend issues a type that the app does not know

- **WHEN** the backend answers with a `credentialType` that the app does not know
- **THEN** the sheet states that the summary is not available, offers no retry, and the app keeps no credential

#### Scenario: Two summaries start at the same time

- **WHEN** two summary requests need a credential at the same moment and none is in memory
- **THEN** the backend receives one credential request and both summaries use its result

#### Scenario: One of two windows is closed

- **GIVEN** two windows on an iPad each opened an AI summary, no credential is in memory, and both wait for the same credential request
- **WHEN** the user closes the summary in the window that started the request
- **THEN** the request completes, its credential is kept, and the summary of the other window uses it

#### Scenario: The AI provider denies permission

- **WHEN** the AI provider answers a summary request with a permission failure
- **THEN** the sheet shows the authentication failure after one summary request, the backend receives no credential request, and the credential in memory is unchanged

##### Example: which credential a summary uses

| Credential in memory | Backend answer | Credential used | In memory afterwards |
| -------------------- | -------------- | --------------- | -------------------- |
| none | new credential | new credential | new credential |
| none | failure | none, the sheet shows the failure | none |
| 60 seconds remain | not asked | the one in memory | unchanged |
| 59 seconds remain | new credential | new credential | new credential |
| 59 seconds remain | failure | none, the sheet shows the failure | none |
| none | new credential after 25 seconds | none, the sheet shows a connection problem | new credential |
| requested at a moment in the future | new credential | new credential | new credential |

### Requirement: Issuing a provider credential is an accepted risk with its precondition

A credential that the backend issues to a genuine app instance can be extracted by the person who controls the device, and works until it ends. The documentation SHALL record this as an evaluated and accepted risk, SHALL name the precondition under which the acceptance holds, and SHALL state what replaces the issued credential when that precondition cannot be met any more.

The precondition is that the conditions of "The backend issues credentials only while the workspace of the AI provider is limited" in `backend-deployment` hold. The documentation SHALL refer to that requirement and SHALL NOT list its conditions again, so that they cannot drift apart. It SHALL NOT claim that an extracted credential works only with the models of the menu: the AI provider limits groups of models, and the spending limit is what bounds the loss.

When one of the conditions stops holding, the developer SHALL pause the issuing until it holds again, as that requirement states. When it cannot be restored, the AI requests SHALL go through the backend, and the app SHALL NOT receive a credential of the AI provider any more.

#### Scenario: The acceptance and its precondition are discoverable

- **WHEN** a reader examines how the credential of the AI provider reaches the app
- **THEN** the documentation states that a credential on a device can be extracted and when it ends, names the requirement of `backend-deployment` that contains the precondition, and states what replaces the issued credential

#### Scenario: Issuing is paused

- **GIVEN** the developer paused the issuing of the production environment
- **WHEN** the last issued credential has ended and the user opens the AI summary
- **THEN** the sheet shows the failure of the backend and offers retry, and the rest of the app keeps working
