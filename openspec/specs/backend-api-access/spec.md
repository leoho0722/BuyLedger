# backend-api-access Specification

## Purpose

規範 BuyLedger 後端對 App 提供的 HTTP API 的共通規則：呼叫者驗證、錯誤格式、欄位命名、版本相容與 log 內容。不涵蓋匯率與幣別清單的內容 (見 `backend-exchange-rates`)、AI 摘要憑證與模型選單 (見 `backend-ai-service`)。

## Requirements

### Requirement: Every backend route accepts only requests that carry a valid App Check token

The backend SHALL require a Firebase App Check token in the `X-Firebase-AppCheck` request header on every route, and SHALL perform the work of a route only after that token passed verification. Verification SHALL check the signature against the public keys published by Firebase, the expiry, the issuer, the audience of the configured Firebase project, and that the App ID carried by the token is in the configured list of accepted App IDs. The list of accepted App IDs SHALL be configuration, so that another platform is accepted by adding its App ID without a code change, and the backend SHALL refuse to start when that list or the Firebase project is empty.

A rejected request SHALL NOT learn which check failed. When a token is rejected and the public keys in memory were loaded more than ten minutes ago, the backend SHALL load the keys again and verify once more before it answers, so that a key rotation at Firebase does not lock the app out. The age of the keys is counted for each running instance of the service.

#### Scenario: A genuine app instance calls a route

- **WHEN** a request carries a token that Firebase issued for an accepted App ID and that has not expired
- **THEN** the backend performs the work of the route and answers with status 200

#### Scenario: A request without a usable token

- **WHEN** a request carries no token, or a token that fails any check
- **THEN** the backend answers with status 401, reads no secret, reads no stored data, and the response does not state which check failed

##### Example: verification outcomes

| Token in the request | Status | Error code |
| -------------------- | ------ | ---------- |
| none | 401 | `app_check_required` |
| random text | 401 | `app_check_invalid` |
| signature by an unknown key | 401 | `app_check_invalid` |
| expired one second ago | 401 | `app_check_invalid` |
| audience of another Firebase project | 401 | `app_check_invalid` |
| App ID that is not in the accepted list | 401 | `app_check_invalid` |
| any token, while the public keys have never been loaded | 503 | `verification_unavailable` |

#### Scenario: Firebase rotates its signing key

- **GIVEN** the public keys in memory were loaded eleven minutes ago and do not contain the key that signed a valid token
- **WHEN** a request carries that token
- **THEN** the backend loads the public keys once, verifies the token again and answers with status 200

#### Scenario: Repeated invalid tokens do not cause repeated key downloads

- **GIVEN** a running instance loaded the public keys one minute ago
- **WHEN** it receives one hundred requests with invalid tokens within the next minute
- **THEN** every request receives status 401 and the instance downloads no public keys

---
### Requirement: Errors have one documented shape and reveal no internals

Every error that the backend produces SHALL be a JSON object `{"error": {"code": <string>, "message": <string>}}` with a status code outside the success range. The set of codes SHALL be documented in `shared/backend-contract/README.md`. The message SHALL be a fixed English sentence for that code and SHALL NOT contain a credential, a token, a resource name of the cloud account, a provider response, or an underlying error text. An unexpected failure SHALL be answered with status 500 and the code `internal`.

An error that the API gateway produces before the request reaches the backend, such as status 429 when a request limit is exceeded or status 404 for an unknown path, does not have this shape. The documentation SHALL therefore instruct clients to classify a failure by its status code first and to treat the body as optional.

#### Scenario: The AI provider refuses the exchange

- **GIVEN** the AI provider answers the exchange of the backend with an error that contains the identifier of the federation rule
- **WHEN** the app requests an AI credential
- **THEN** the response has status 503 and the code `credential_unavailable`, and contains neither the identifier nor the text of the underlying error

#### Scenario: The cloud provider refuses the identity token

- **GIVEN** the cloud provider denies the identity token with a message that contains the name of the role and the account identifier
- **WHEN** the app requests an AI credential
- **THEN** the response has status 503 and the code `credential_unavailable`, and contains neither the name of the role nor the account identifier

##### Example: error codes

| Status | Code | Condition |
| ------ | ---- | --------- |
| 400 | `invalid_request` | the body is not valid JSON, exceeds 4 KB, or a field is missing or malformed |
| 400 | `unsupported_provider` | the AI provider is not in the model menu |
| 401 | `app_check_required` | no App Check token |
| 401 | `app_check_invalid` | the App Check token failed verification |
| 404 | `unsupported_base` | the base currency is not served |
| 500 | `internal` | an unexpected failure |
| 503 | `verification_unavailable` | the App Check public keys have never been loaded |
| 503 | `rates_unavailable` | no exchange rates or currency list have been stored yet |
| 503 | `credential_unavailable` | no access token of the AI provider can be obtained |

---
### Requirement: Field names in JSON bodies are camelCase

Every field name in a JSON request or response body of the backend SHALL be camelCase: a lowercase first letter, followed only by ASCII letters and digits. The keys inside `rates` are currency codes, which are data and not field names, and SHALL keep their uppercase spelling. An error code is a value, so this rule does not apply to it, and neither does it apply to the value of `credentialType`. The backend tests SHALL check the field names of every sample in `shared/backend-contract/`.

#### Scenario: A client sends or reads a body

- **WHEN** a client sends or reads the JSON body of a route
- **THEN** the body uses the field names that the table lists for it

##### Example: field names per body

| Body | Field names |
| ---- | ----------- |
| response of `GET /v1/exchange-rates/{base}` | `base`, `updatedAt`, `nextUpdateAt`, `source`, `rates` |
| response of `GET /v1/currencies` | `updatedAt`, `codes` |
| response of `GET /v1/ai-models` | `providers`; in each provider `id`, `defaultModel`, `models`; in each model `id`, `name` |
| request of `POST /v1/ai-credentials` | `provider`, `publicKey` |
| response of `POST /v1/ai-credentials` | `provider`, `credentialType`, `sealedKey`, `expiresAfter` |
| error | `error`; in it `code`, `message` |

#### Scenario: A sample uses another spelling

- **WHEN** a sample in `shared/backend-contract/` contains a field named `updated_at`
- **THEN** the backend tests fail and name the file and the field

#### Scenario: A request uses another spelling

- **WHEN** a credential request carries `public_key` instead of `publicKey`
- **THEN** the response has status 400 and the code `invalid_request`, because the required field is missing

---
### Requirement: Published routes stay compatible with released apps

A route under `/v1` SHALL keep every published field with its name, type and meaning, because an installed app keeps calling it until the user updates. New optional fields, new routes and new error codes SHALL be additions only. A change that an existing app cannot read SHALL use a new version prefix while `/v1` keeps working.

An addition is safe only when the reader ignores what it does not know. `shared/backend-contract/README.md` SHALL therefore require every client to ignore an unknown field at any level of a response and an unknown AI provider in the model menu and to handle an unknown error code by its status code alone, and the backend SHALL ignore an unknown field in a request.

For every route, `shared/backend-contract/` SHALL contain a sample of the response and, when the route has a request body, of the request; the backend tests SHALL compare the output of the real handlers with these samples. For the exchange rates and the currency list, the compared output SHALL come from a provider response that passed through the refresh and the storage format. For every response sample, including the error sample, `shared/backend-contract/future/` SHALL contain a second version that adds one unknown field to every object and one unknown provider to the model menu. The keys of `rates` are data, so this version SHALL NOT add a key there. The tests of every client SHALL read the same result from both versions, and the backend tests SHALL confirm that the two versions are equal once the additions are removed.

#### Scenario: A handler renames a published field

- **WHEN** the handler of `GET /v1/exchange-rates/{base}` returns `updateTime` instead of `updatedAt`
- **THEN** the backend tests fail because the output differs from the sample in `shared/backend-contract/`

#### Scenario: A client reads a response of a later backend

- **WHEN** a client test reads a response sample and its version in `shared/backend-contract/future/`
- **THEN** both give the same result, and the unknown fields and the unknown provider cause no error

#### Scenario: Only one version of a sample is changed

- **WHEN** a pull request adds a field to a response sample and not to its version in `shared/backend-contract/future/`
- **THEN** the backend tests fail and name the file

#### Scenario: A newer app sends an unknown field

- **WHEN** a credential request carries `provider`, `publicKey` and one field that the backend does not know
- **THEN** the backend handles the request as if that field were absent

#### Scenario: A sample is changed

- **WHEN** a pull request changes a file in `shared/backend-contract/`
- **THEN** the backend checks and the iOS unit tests both run on that pull request

---
### Requirement: Backend logs carry only diagnostic fields

The backend SHALL write one structured log entry per request that contains the request identifiers of the function runtime and of the gateway, the route, the status code, the duration, the platform of the app when its token was accepted and, for a failure, the error code. A failure of an upstream service SHALL additionally be logged with its category, and so SHALL a rejected token, so that a wrong list of App IDs can be told from a forged or expired token; the response SHALL NOT tell them apart. A failed reload of the token verification keys SHALL be logged even though the request is answered as an invalid token. A log entry SHALL NOT contain an App Check token, a public key sent by the app, a sealed or plain credential, an identity token of the cloud provider, an identifier of the federation rule or of the organization at the AI provider, a request or response body, an IP address, or a device identifier.

#### Scenario: Inspecting the log of a credential request

- **GIVEN** a request for an AI credential carries a known token and a known public key, and the identity token, the access token and the identifiers of the AI provider have known values
- **WHEN** the request is handled
- **THEN** the log contains one entry with the request identifier, the route `POST /v1/ai-credentials`, the status and the duration, and none of the known values appears in the log output

---
### Requirement: Backend responses are not stored by HTTP caches

Every response of the backend SHALL carry the header `Cache-Control: no-store`, because the app keeps its own copies with its own expiry rules and a second copy in an HTTP cache would outlive them.

#### Scenario: Reading any response

- **WHEN** the backend answers any request, successful or not
- **THEN** the response carries `Cache-Control: no-store`
