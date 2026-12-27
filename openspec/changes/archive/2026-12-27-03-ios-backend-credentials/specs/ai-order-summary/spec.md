## MODIFIED Requirements

### Requirement: AI summary setting and model configuration

The settings page SHALL provide a toggle that persists whether AI summary is enabled. The system SHALL persist the AI summary provider together with a model name for that provider, defaulting to the default provider and that provider's default model. No build SHALL present a control to change the provider in this version.

In every build the settings page SHALL provide a control to choose the model from the menu that the backend provides for the selected provider, and SHALL show each model with the display name of the menu. A Debug build SHALL additionally accept a custom model name. The app SHALL keep the last menu it received and SHALL request it again when the settings page or the AI summary sheet needs it and the stored menu is older than 24 hours; when that request fails, the stored menu SHALL stay in use. The summary sheet SHALL request the menu at the same time as the credential and SHALL wait for it at most five seconds. After that it SHALL choose the model as if the request had failed, and a menu that arrives later SHALL be stored for the next use. When no menu has ever been received, the settings page SHALL show the model in use and an unavailable state with a retry action instead of a list of models from the source code. A provider in the menu that the installed version does not support SHALL be ignored.

The default model of a provider SHALL be the default model of the menu, or the built-in default model of the app while no menu has been received. A model equal to the default model SHALL be stored as following the default rather than as a fixed name, so that a later change of the default model applies to installations where the user never chose another model. When a stored model name is not in the received menu, a Release build SHALL use the default model and SHALL keep the stored name unchanged, and a Debug build SHALL use the stored name. While no menu has been received, the stored model name SHALL be used. A stored model name SHALL be used only together with the provider it was saved with. When no provider is stored, as for values written before providers were introduced, or the stored provider is not a supported provider, the system SHALL use the default provider and its default model and SHALL NOT send the stored model name to any provider.

Renaming the code identifiers that hold these settings SHALL NOT change the keys under which they are stored, so that a value persisted by an earlier version is still read after an update.

#### Scenario: Toggle persists across launches

- **WHEN** the user changes the AI summary toggle
- **THEN** the new value is persisted and restored on the next launch

#### Scenario: Choosing a model from the backend menu

- **GIVEN** the menu contains `claude-haiku-5-5`, `claude-sonnet-5-6` and `claude-opus-5-6`, and its default model is `claude-sonnet-5-6`
- **WHEN** the user opens the model control on the settings page of a Release build and chooses the entry for `claude-haiku-5-5`
- **THEN** the control lists exactly these three models with the display names of the menu, the choice persists across launches, and the next summary request uses `claude-haiku-5-5`

#### Scenario: A custom model is available only in Debug

- **WHEN** the model control is opened in a Debug build and in a Release build
- **THEN** only the Debug build offers an entry for a custom model name

#### Scenario: The menu has never been received

- **WHEN** the user opens the settings page and the backend has never returned a menu
- **THEN** the page shows the model in use and an unavailable state with a retry action, and lists no other models

#### Scenario: The menu cannot be refreshed

- **GIVEN** a menu was received two days ago
- **WHEN** the user opens the settings page and the request for the menu fails
- **THEN** the model control lists the models of the stored menu

#### Scenario: The menu does not arrive while a summary is requested

- **GIVEN** the stored menu is two days old, the stored model is `claude-haiku-5-5`, and a usable credential is in memory
- **WHEN** the user opens the AI summary sheet and the backend does not answer the request for the menu
- **THEN** the summary is requested at most five seconds later with the model that the stored menu gives for `claude-haiku-5-5`

#### Scenario: A toggle saved before an identifier rename is still read

- **WHEN** the AI summary toggle was turned on by a version that used a different code identifier for it, and the app is updated
- **THEN** the toggle is still on after the update, because the stored key did not change

#### Scenario: A model saved before providers existed is not sent to the new provider

- **WHEN** the stored settings contain a model name but no provider, and the settings are read
- **THEN** the provider is the default provider and the model is that provider's default model

##### Example: the model a summary uses

| Stored provider | Stored model | Received menu (default first) | Build | Model used |
| --------------- | ------------ | ----------------------------- | ----- | ---------- |
| never written | never written | none | any | `claude-sonnet-5-6` |
| never written | `gemma4:31b-cloud` | `claude-sonnet-5-6`, `claude-haiku-5-5` | any | `claude-sonnet-5-6` |
| `anthropic` | empty | `claude-sonnet-5-6`, `claude-haiku-5-5` | any | `claude-sonnet-5-6` |
| `anthropic` | empty | `claude-haiku-5-5`, `claude-sonnet-5-6` | any | `claude-haiku-5-5` |
| `anthropic` | `claude-haiku-5-5` | `claude-sonnet-5-6`, `claude-haiku-5-5` | any | `claude-haiku-5-5` |
| `anthropic` | `claude-haiku-5-5` | none | any | `claude-haiku-5-5` |
| `anthropic` | `claude-opus-5-5` | `claude-sonnet-5-6`, `claude-haiku-5-5` | Release | `claude-sonnet-5-6`, the stored name stays |
| `anthropic` | `claude-opus-5-5` | `claude-sonnet-5-6`, `claude-haiku-5-5` | Debug | `claude-opus-5-5` |
| `retired-provider` | `some-model` | `claude-sonnet-5-6`, `claude-haiku-5-5` | any | `claude-sonnet-5-6` |

#### Scenario: Saving settings writes the provider with the model

- **WHEN** the settings are saved with a provider and a model
- **THEN** the provider is persisted, and the model is persisted as following the default when it equals the default model, otherwise as the chosen name

##### Example: stored values after saving with the default model `claude-sonnet-5-6`

| Saved provider | Saved model | Stored provider | Stored model |
| -------------- | ----------- | --------------- | ------------ |
| `anthropic` | `claude-sonnet-5-6` | `anthropic` | empty (follows the default) |
| `anthropic` | `claude-haiku-5-5` | `anthropic` | `claude-haiku-5-5` |

### Requirement: Failure handling shows empty/error state without fake data

When a summary cannot be produced, because the credential cannot be obtained, the provider rejects it, a transport error occurs, or a non-success HTTP status is returned, the sheet SHALL present a failure state with a retry action and SHALL NOT display fabricated summary content.

Obtaining the credential, including the App Check token, SHALL take at most 20 seconds before the sheet shows a connection problem. The time spent on obtaining the credential and the model menu SHALL NOT count towards the overall duration limit of the stream. A failure to obtain the credential SHALL be shown with the category of the networking layer: an app verification failure as such, a transport failure as a connection problem, a status code as a server error with that code, and an unreadable response as a response that could not be parsed.

The backend can stop issuing credentials to an app version. When the menu that the app obtained contains no provider that the app supports, or the backend answers the request for a credential with status 400 and the code `unsupported_provider` or with a type that the app does not know, the sheet SHALL state that the summary is not available, SHALL NOT offer retry, and SHALL NOT send a request with a credential in memory.

Failures reported by the chat client SHALL map to the sheet's existing failure categories: an invalid credential or a permission failure SHALL be shown as an authentication failure; an exhausted quota as quota exhaustion; rate limiting as a server error with status 429; an unavailable service as a server error with its status code; a network failure as a connection problem; an unreadable response as a response that could not be parsed; and a rejected request, a refusal, or a chat client failure that the app does not recognize as a service error with a short code. An error that does not come from the chat client SHALL be shown as a general failure without a code. An issued credential that the AI provider rejects as invalid SHALL first be replaced as `api-key-handling` requires; the authentication failure SHALL be shown only when the backend returns the rejected credential again or the AI provider rejects the new one too, and a failure of the replacement itself SHALL be shown like any failure to obtain the credential. A cancelled stream SHALL end without surfacing an error.

#### Scenario: The backend cannot be reached and no credential is in memory

- **WHEN** the user opens the summary sheet, no usable credential is in memory, and the backend does not answer within 20 seconds
- **THEN** the sheet shows a failure state indicating a connection problem, offers retry, and sends no request to the AI provider

#### Scenario: The device does not support app verification

- **WHEN** the user opens the summary sheet, no usable credential is in memory, and App Check provides no token
- **THEN** the sheet shows a failure state stating that the app could not be verified, offers retry, and sends no request to the AI provider

#### Scenario: The backend no longer serves this app version

- **GIVEN** a usable credential is in memory
- **WHEN** the user opens the summary sheet and the menu of the backend contains only the provider `example-provider`
- **THEN** the sheet states that the summary is not available, offers no retry, and sends no request to the AI provider

#### Scenario: Obtaining the credential takes several seconds

- **GIVEN** the backend needs six seconds to issue the credential
- **WHEN** the AI provider then streams content for 28 seconds and completes
- **THEN** the sheet shows the complete summary without a statement that it was cut short

#### Scenario: Service or transport error

- **WHEN** the service returns an authentication failure, a non-success status, or a transport error occurs
- **THEN** the sheet shows a failure state with a friendly message and a retry action, and no partial fabricated content is presented as success

##### Example: failure while obtaining the credential

| Failure | Failure shown by the sheet |
| ------- | -------------------------- |
| App Check provides no token | app verification failed |
| the backend rejects the renewed token | app verification failed |
| no connection, or 20 seconds have passed | connection problem |
| status 400 with the code `unsupported_provider` | summary not available, without retry |
| status 200 with a `credentialType` that the app does not know | summary not available, without retry |
| status 429 | server error (429) |
| status 503 | server error (503) |
| the response cannot be read or the sealed credential cannot be opened | response could not be parsed |

##### Example: chat client failure mapping

| Chat client failure | Failure shown by the sheet |
| ------------------- | -------------------------- |
| invalid credential, and the backend returned the same one | AI service authentication failed |
| invalid credential, and the backend cannot be reached for another one | connection problem |
| permission denied | AI service authentication failed |
| quota exceeded | API quota exhausted |
| rate limited | server error (429) |
| service unavailable with status 529 | server error (529) |
| network failure | connection problem |
| unreadable response | response could not be parsed |
| invalid request | service error (invalid_request) |
| refused | service error (refused) |
| an error that does not come from the chat client | summary failed, without a code |
| cancelled | no failure; the stream ends |

### Requirement: AI summary provider is a configured value with a single extension point

The AI summary SHALL be produced by an AI provider selected from a closed list of supported providers, together with a model name for that provider. Each supported provider SHALL define its identifier, which is also the provider identifier of the backend, and its built-in default model. The selectable models and the credential SHALL come from the backend, and the summary request SHALL be sent through a provider-neutral chat client built for the selected provider and the type of the credential. Supporting an additional provider SHALL require adding it to the provider list, to the client construction for providers and to the backend, and SHALL NOT require changing the summary sheet's store or view. In this version the only supported provider SHALL be Anthropic, with identifier `anthropic` and built-in default model `claude-sonnet-5-6`.

The request for the selected provider SHALL carry the summary prompt as a single user message, SHALL carry the selected model, and SHALL carry its credential only in a request header, never in the request URL.

#### Scenario: The default configuration summarizes with Claude Sonnet 5.6

- **GIVEN** the menu of the backend names `claude-sonnet-5-6` as the default model of `anthropic`
- **WHEN** the user has never chosen a provider or model and opens the AI summary sheet
- **THEN** the summary request is sent to Anthropic with model `claude-sonnet-5-6`, the prompt as the only user message, and the issued access token as a bearer token in the `Authorization` header

#### Scenario: The summary sheet passes the configured provider and model

- **WHEN** the orders tab presents the AI summary sheet while the settings hold provider `anthropic` and model `claude-haiku-5-5`
- **THEN** the sheet requests the summary from provider `anthropic` with model `claude-haiku-5-5` and uses the credential issued for `anthropic`

#### Scenario: The backend offers a provider that this version does not support

- **WHEN** the received menu contains the providers `anthropic` and `other`
- **THEN** the settings page offers the models of `anthropic`, shows nothing of `other`, and reports no failure
