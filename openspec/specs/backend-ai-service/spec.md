# backend-ai-service Specification

## Purpose

規範後端如何把 AI 摘要用的供應商憑證交給 App，以及如何提供可選擇的模型。不涵蓋 App 端保存與更新憑證的規則 (見 `api-key-handling`)，也不涵蓋摘要本身的產生與畫面 (見 `ai-order-summary`)。

## Requirements

### Requirement: The backend provides the menu of selectable AI models

`GET /v1/ai-models` SHALL return the supported AI providers, and for each provider its identifier, its default model and its selectable models with a model identifier and a display name. The menu SHALL be a file in the repository that is compiled into the service, so that every change to it is reviewed and deployed like code. The build SHALL fail when the menu has no provider, a provider has no model, a model identifier or a provider identifier occurs twice, a display name is empty, or a default model is not among the models of its provider. The contract sample of this route SHALL be produced from a menu that exists only in the tests, so that a change to the menu does not change the contract.

A model SHALL be in the menu only when the request code of every app that uses the menu has produced complete summaries with it within the overall duration limit that `ai-order-summary` sets. Each app sends the request itself, and a model can reject a request format that another model accepts or need more time than the app allows. An app for a new platform SHALL be tried with every model of the menu before it is released.

#### Scenario: Reading the menu

- **WHEN** the app requests `GET /v1/ai-models`
- **THEN** the response lists every provider of the menu file with its identifier and its default model, and every model of that provider with its identifier and its display name, in the order of the file

#### Scenario: A candidate model is too slow for one app

- **GIVEN** a candidate model with which the iOS app has produced complete summaries within the limit
- **WHEN** a trial with the request code of the Android app reaches the overall duration limit before the summary is complete
- **THEN** the model is not added to the menu

#### Scenario: A menu with an unknown default

- **WHEN** the menu file names a default model that is not in the model list of its provider
- **THEN** the backend tests fail and name the provider

---
### Requirement: The provider credential leaves the backend only sealed to the requesting app instance

`POST /v1/ai-credentials` SHALL accept the identifier of an AI provider and an X25519 public key that the app generated for this request, and SHALL return a credential for that provider encrypted with HPKE (RFC 9180) in base mode with DHKEM(X25519, HKDF-SHA256), HKDF-SHA256 and AES-256-GCM. The HPKE `info` value SHALL be the UTF-8 text `buyledger/v1/ai-credentials/<provider>`, so that a sealed credential is usable only for this purpose and provider. The returned `sealedKey` SHALL be the Base64 text of the 32-byte encapsulated key followed by the ciphertext. Base64 text in both directions SHALL use the standard alphabet with padding (RFC 4648, section 4) and no line breaks.

A credential SHALL NOT appear unencrypted in a response, a log entry or an error message. The key of the exchange rate provider SHALL NOT be available through any route.

#### Scenario: An app instance obtains the credential

- **GIVEN** an app instance generated a key pair and the AI provider issued the access token `test-token-not-real`
- **WHEN** it requests a credential for `anthropic` with its public key
- **THEN** the response has status 200, and opening `sealedKey` with the private key and the info `buyledger/v1/ai-credentials/anthropic` yields `test-token-not-real`

#### Scenario: Another key pair cannot open the response

- **WHEN** the `sealedKey` of a response is opened with a private key that does not belong to the public key of the request
- **THEN** opening fails

#### Scenario: Two requests with the same public key

- **WHEN** two requests carry the same public key
- **THEN** the two `sealedKey` values differ, because each response uses a new ephemeral key

#### Scenario: Swift and Kotlin read the shared sealed sample

- **WHEN** a client test loads the test private key of the sealed sample in `shared/backend-contract/` with the library that the app uses
- **THEN** the public key that it derives, written as the app writes it into a request, equals the public key in that file, and opening the sealed content yields the plaintext stated in that file

---
### Requirement: The credential response states how the credential is sent and how long it lasts

The response of `POST /v1/ai-credentials` SHALL carry `credentialType` and `expiresAfter`. The value `access_token` SHALL mean that the app sends the credential as a bearer token in the `Authorization` header of its requests to the provider, and the value `api_key` SHALL mean that the app sends it in the API key header of the provider. The backend SHALL issue only `access_token`. The value `api_key` is documented so that a released app keeps working when the backend has to return to API keys. `shared/backend-contract/README.md` SHALL require every client to support both values and to treat any other value as if this version of the app were no longer offered the AI summary. `shared/backend-contract/` SHALL contain a sample of a response for each of the two values and one for an unknown value, and the README SHALL require the tests of every client to read all three.

`expiresAfter` SHALL be the number of whole seconds, counted from the moment at which the backend produces the response, after which the app no longer uses the credential and requests another one. It has this meaning for every value of `credentialType`. It SHALL be at least 300. For an `access_token` it SHALL NOT be longer than the time for which the provider still accepts the token. The README SHALL instruct clients to count it from the moment at which they sent the request, and to use a limit below 300 seconds when they decide whether a stored credential is still usable. It is a duration and not a point in time, so that a wrong clock on the device does not change the result.

#### Scenario: Reading a new token

- **GIVEN** the provider issued an access token that lasts 3600 seconds
- **WHEN** an app requests a credential 60 seconds later
- **THEN** `credentialType` is `access_token` and `expiresAfter` is 3540

#### Scenario: The backend returns to API keys later

- **GIVEN** an installed app was released while the backend issued only access tokens
- **WHEN** a client test reads the sample whose `credentialType` is `api_key`
- **THEN** the client accepts the credential, sends it in the API key header of the provider, and requests another one after `expiresAfter` seconds

#### Scenario: A credential type that the app does not know

- **WHEN** a client test reads the sample whose `credentialType` is unknown
- **THEN** the client treats the AI summary as no longer offered by this version of the app and stores no credential

#### Scenario: A token is close to its end

- **GIVEN** the token in memory lasts another 299 seconds and a new one cannot be obtained
- **WHEN** an app requests a credential
- **THEN** the response has status 503 with the code `credential_unavailable`, and the token is not issued

---
### Requirement: A credential request is validated before a credential is obtained

The backend SHALL reject a request whose provider is not in the model menu with the code `unsupported_provider`, and a request whose public key is missing, is not Base64 in the documented form, does not decode to 32 bytes or is not a usable X25519 public key with the code `invalid_request`. Both SHALL use status 400, and neither SHALL cause a request to the cloud provider or to the AI provider.

#### Scenario: An unusable public key

- **WHEN** a request carries a public key that fails validation
- **THEN** the response has status 400 and the code `invalid_request`, and no token is requested

##### Example: request validation

| Provider | Public key | Result |
| -------- | ---------- | ------ |
| `anthropic` | the 32 bytes of a generated public key | accepted |
| `openai` | the 32 bytes of a generated public key | `unsupported_provider` |
| `anthropic` | missing | `invalid_request` |
| `anthropic` | 31 bytes | `invalid_request` |
| `anthropic` | 32 zero bytes | `invalid_request` |
| `anthropic` | text that is not Base64 | `invalid_request` |
| `anthropic` | the 32 bytes of a generated public key as Base64 without padding | `invalid_request` |

---
### Requirement: The backend exchanges its cloud identity for a short-lived provider credential

The backend SHALL NOT hold a long-lived credential of the AI provider. The function that answers app requests SHALL obtain a signed identity token from the cloud provider, addressed only to the AI provider and valid for 1800 seconds, and SHALL exchange it at the AI provider for an access token. The access token SHALL last at most 3600 seconds, SHALL be limited to calling models, and SHALL belong to the workspace of the environment that issues it. The backend SHALL compare the permission that the AI provider states in its answer with the permission to call models, and SHALL NOT issue a token with any other permission. Every attempt to exchange SHALL use a new identity token, because the AI provider accepts each of them once.

The backend SHALL keep the access token in memory and issue the same token to every app instance until less than 1800 seconds of it remain, and SHALL then obtain a new one before it answers. When that fails and at least 300 seconds of the token in memory remain at the moment at which the backend produces the response, the backend SHALL issue the token in memory. When less remains at that moment or no token is in memory, the route SHALL answer with status 503 and the code `credential_unavailable`. The backend SHALL count the lifetime of a token from the moment before it sends the exchange, and SHALL measure it with the wall clock, because the function can be suspended between two requests. Every failed attempt SHALL be logged once with its category, whether the request that caused it succeeds or not. After a failure the backend SHALL wait 30 seconds before it tries again. Requests that arrive while a token is being obtained SHALL wait for that attempt and SHALL NOT start another one. Obtaining a token SHALL take at most five seconds in total.

An answer of the AI provider that carries no token, whose token type is not a bearer token, whose token contains a space or anything but printable ASCII characters, whose stated permission is missing or is not the one to call models, or whose token lasts less than 300 seconds when the exchange ends SHALL be treated as a failure. The token and the waiting time apply to each running instance of the service.

#### Scenario: Ten apps request a credential at the same time

- **GIVEN** a running instance has no token in memory
- **WHEN** it handles ten credential requests at the same time
- **THEN** every response carries the same token, and the AI provider receives one exchange

#### Scenario: Half of the lifetime has passed

- **GIVEN** the token in memory lasts another 1799 seconds
- **WHEN** a credential is requested and the exchange succeeds
- **THEN** the response carries the new token

#### Scenario: The AI provider is unavailable after the first exchange

- **GIVEN** the token in memory lasts another 1000 seconds
- **WHEN** a credential is requested and the AI provider does not answer the exchange
- **THEN** the response has status 200 with the token in memory and `expiresAfter` 1000 less the seconds that the attempt took, and the failure category is logged

#### Scenario: The AI provider has never answered

- **WHEN** one running instance receives ten credential requests within ten seconds while it has no token in memory and the AI provider rejects the exchange
- **THEN** every request receives status 503 with the code `credential_unavailable`, the AI provider receives one exchange, and the log contains one entry with the failure category of that exchange

#### Scenario: The federation rule grants more than calling models

- **GIVEN** the federation rule was created with a permission that also allows managing the workspace
- **WHEN** the AI provider answers the exchange with a token of that permission
- **THEN** the backend discards the token, logs the category `wrong-scope`, and issues it to no app

#### Scenario: The attempt uses up the remaining lifetime

- **GIVEN** the token in memory lasts another 303 seconds when a request arrives
- **WHEN** the exchange ends without an answer after 5 seconds
- **THEN** the response has status 503 with the code `credential_unavailable`, because only 298 seconds remain

##### Example: remaining lifetime of the token in memory

| Remaining when the request arrives | Exchange | Remaining when the response is produced | Result |
| ---------------------------------- | -------- | --------------------------------------- | ------ |
| 1800 | not attempted | 1800 | the token in memory |
| 1799 | succeeds after 1 second | 1798 | the new token |
| 1799 | fails after 1 second | 1798 | the token in memory |
| 301 | fails after 1 second | 300 | the token in memory |
| 300 | fails after 1 second | 299 | `credential_unavailable` |
| 303 | ends without an answer after 5 seconds | 298 | `credential_unavailable` |
