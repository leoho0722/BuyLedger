## MODIFIED Requirements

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

### Requirement: Backend logs carry only diagnostic fields

The backend SHALL write one structured log entry per request that contains the request identifiers of the function runtime and of the gateway, the route, the status code, the duration, the platform of the app when its token was accepted and, for a failure, the error code. A failure of an upstream service SHALL additionally be logged with its category, and so SHALL a rejected token, so that a wrong list of App IDs can be told from a forged or expired token; the response SHALL NOT tell them apart. A failed reload of the token verification keys SHALL be logged even though the request is answered as an invalid token. A log entry SHALL NOT contain an App Check token, a public key sent by the app, a sealed or plain credential, an identity token of the cloud provider, an identifier of the federation rule or of the organization at the AI provider, a request or response body, an IP address, or a device identifier.

#### Scenario: Inspecting the log of a credential request

- **GIVEN** a request for an AI credential carries a known token and a known public key, and the identity token, the access token and the identifiers of the AI provider have known values
- **WHEN** the request is handled
- **THEN** the log contains one entry with the request identifier, the route `POST /v1/ai-credentials`, the status and the duration, and none of the known values appears in the log output

