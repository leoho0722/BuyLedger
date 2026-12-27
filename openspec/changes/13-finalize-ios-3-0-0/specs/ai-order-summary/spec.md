## MODIFIED Requirements

### Requirement: AI summary provider is a configured value with a single extension point

The AI summary SHALL be produced by an AI provider selected from a closed list of supported providers, together with a model name for that provider. Each supported provider SHALL define its identifier, which is also the provider identifier of the backend, and its built-in default model. The selectable models SHALL come from the backend. The credential SHALL be the API key that the user saved for the selected provider, or the credential that the backend issues when the user saved none, as `api-key-handling` defines; which of the two is used SHALL NOT change the selectable models. The summary request SHALL be sent through a provider-neutral chat client built for the selected provider and the type of the credential. Supporting an additional provider SHALL require adding it to the provider list, to the client construction for providers and to the backend, and SHALL NOT require changing the state handling or the view of the summary sheet. In this version the only supported provider SHALL be Anthropic, with identifier `anthropic` and built-in default model `claude-sonnet-5-6`.

The request for the selected provider SHALL carry the summary prompt as a single user message, SHALL carry the selected model, and SHALL carry its credential only in a request header, never in the request URL.

#### Scenario: The default configuration summarizes with Claude Sonnet 5.6

- **GIVEN** the menu of the backend names `claude-sonnet-5-6` as the default model of `anthropic`, and the user has saved no key of their own
- **WHEN** the user has never chosen a provider or model and opens the AI summary sheet
- **THEN** the summary request is sent to Anthropic with model `claude-sonnet-5-6`, the prompt as the only user message, and the issued access token as a bearer token in the `Authorization` header

#### Scenario: The summary sheet passes the configured provider and model

- **GIVEN** the user has saved no key of their own
- **WHEN** the orders screen presents the AI summary sheet while the settings hold provider `anthropic` and model `claude-haiku-5-5`
- **THEN** the sheet requests the summary from provider `anthropic` with model `claude-haiku-5-5` and uses the credential issued for `anthropic`

#### Scenario: A user's own key with a model of the menu

- **GIVEN** the user saved their own key for `anthropic` and chose `claude-haiku-5-5` from the menu of the backend
- **WHEN** the user opens the AI summary sheet
- **THEN** the summary request is sent to Anthropic with model `claude-haiku-5-5` and the user's own key in the API key header of the provider, and the settings page offers the same models as before the key was saved

#### Scenario: The backend offers a provider that this version does not support

- **WHEN** the received menu contains the providers `anthropic` and `other`
- **THEN** the settings page offers the models of `anthropic`, shows nothing of `other`, and reports no failure

### Requirement: Failure handling shows empty/error state without fake data

When a summary cannot be produced, because the credential cannot be obtained, the provider rejects it, a transport error occurs, or a non-success HTTP status is returned, the sheet SHALL present a failure state with a retry action and SHALL NOT display fabricated summary content.

Obtaining the credential, including the App Check token, SHALL take at most 20 seconds before the sheet shows a connection problem. The time spent on obtaining the credential and the model menu SHALL NOT count towards the overall duration limit of the stream. A failure to obtain the credential SHALL be shown with the category of the networking layer: an app verification failure as such, a transport failure as a connection problem, a status code as a server error with that code, and an unreadable response as a response that could not be parsed.

The backend can stop issuing credentials to an app version. When the menu that the app obtained contains no provider that the app supports, or the backend answers the request for a credential with status 400 and the code `unsupported_provider` or with a type that the app does not know, the sheet SHALL state that the summary is not available, SHALL NOT offer retry, and SHALL NOT send a request with a credential in memory. This SHALL NOT affect a user who saved their own key: `api-key-handling` defines which key the summary uses, and the model SHALL be the one that the user chose or else the built-in default model of the app.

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
