# backend-ai-service Specification

## Purpose

規範後端如何把 AI 摘要用的供應商憑證交給 App，以及如何提供可選擇的模型。不涵蓋 App 端保存與更新憑證的規則 (見 `api-key-handling`)，也不涵蓋摘要本身的產生與畫面 (見 `ai-order-summary`)。

## Requirements

### Requirement: The provider key leaves the backend only sealed to the requesting app instance

`POST /v1/ai-credentials` SHALL accept the identifier of an AI provider and an X25519 public key that the app generated for this request, and SHALL return the provider key encrypted with HPKE (RFC 9180) in base mode with DHKEM(X25519, HKDF-SHA256), HKDF-SHA256 and AES-256-GCM. The HPKE `info` value SHALL be the UTF-8 text `buyledger/v1/ai-credentials/<provider>`, so that a sealed key is usable only for this purpose and provider. The returned `sealedKey` SHALL be the Base64 text of the 32-byte encapsulated key followed by the ciphertext. Base64 text in both directions SHALL use the standard alphabet with padding (RFC 4648, section 4) and no line breaks. The response SHALL also carry `refreshAfter`, the number of seconds after which the app requests the key again, with the value 86400.

The provider key SHALL NOT appear unencrypted in a response, a log entry or an error message. The key of the exchange rate provider SHALL NOT be available through any route.

#### Scenario: An app instance obtains the key

- **GIVEN** an app instance generated a key pair and the provider key is `test-key-not-real`
- **WHEN** it requests a credential for `anthropic` with its public key
- **THEN** the response has status 200, `refreshAfter` is 86400, and opening `sealedKey` with the private key and the info `buyledger/v1/ai-credentials/anthropic` yields `test-key-not-real`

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
### Requirement: A credential request is validated before the key is read

The backend SHALL reject a request whose provider is not in the model menu with the code `unsupported_provider`, and a request whose public key is missing, is not Base64 in the documented form, does not decode to 32 bytes or is not a usable X25519 public key with the code `invalid_request`. Both SHALL use status 400, and neither SHALL read the secret store.

#### Scenario: An unusable public key

- **WHEN** a request carries a public key that fails validation
- **THEN** the response has status 400 and the code `invalid_request`, and the secret store is not read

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
### Requirement: The provider key is read from the secret store with a bounded cache

The backend SHALL read the provider key from the secret store and keep it in memory for at most five minutes, so that a replaced key is in use within five minutes without a new deployment. When a later read fails and a previously read key is in memory, the backend SHALL keep using that key and log the failure category. When no key is in memory, the route SHALL answer with status 503 and the code `credential_unavailable`, and the backend SHALL wait 30 seconds before it reads the secret store again. A stored value that is empty, contains a space or anything but printable ASCII characters, or contains `{` or `"` because the key was stored as a JSON document, SHALL be treated as a failed read. The cache and the waiting time apply to each running instance of the service.

#### Scenario: The key is replaced

- **GIVEN** the backend read the key four minutes ago and the stored key has been replaced since
- **WHEN** a credential is requested two minutes later
- **THEN** the backend reads the secret store again and seals the new key

#### Scenario: The secret store is unavailable after the first read

- **GIVEN** the backend read the key six minutes ago
- **WHEN** a credential is requested and the secret store does not answer
- **THEN** the response has status 200 with the previously read key, and the failure category is logged

#### Scenario: The secret store has never answered

- **WHEN** one running instance receives ten credential requests within ten seconds while it has no key in memory and the secret store does not answer
- **THEN** every request receives status 503 with the code `credential_unavailable`, and the instance calls the secret store once
