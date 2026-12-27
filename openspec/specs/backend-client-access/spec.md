# backend-client-access Specification

## Purpose

規範 App 呼叫 BuyLedger 後端的方式：請求的唯一出口、App Check token 的取得與更新、主機設定、如何讀取日後多出來的內容，以及匯率與幣別清單的讀取。不涵蓋後端本身的行為 (見 `backend-api-access`)，也不涵蓋 AI 摘要憑證的使用與更新 (見 `api-key-handling`)。

## Requirements

### Requirement: Every backend request goes through one client that attaches an App Check token

The app SHALL send every request to the BuyLedger backend through one client type. That client SHALL compose the address from the configured host with HTTPS, SHALL attach the App Check token in the `X-Firebase-AppCheck` header, and SHALL apply a timeout of 15 seconds to obtaining the token and of 15 seconds to each request. No other code SHALL compose a backend address or attach the token.

The client SHALL ask App Check for a token only when it sends a request, and the automatic renewal of tokens in the background SHALL be off. When no token can be obtained, the client SHALL NOT send the request. It SHALL then report a transport failure when App Check states that its server cannot be reached or when the 15 seconds have passed, and an app verification failure otherwise.

When the backend answers with status 401, the client SHALL obtain a new token from App Check once and send the request once more. When the second answer has status 401 too, the client SHALL report an app verification failure. No other answer SHALL cause a second attempt.

When the caller stops waiting, the client SHALL return at once and SHALL NOT send a request after that, also between the two attempts.

The request for an AI credential SHALL carry a limited-use token of App Check, also in the second attempt, whose lifetime is shorter than that of the token for the other routes, because whoever reads the headers of that request could obtain a credential with the token and a public key of their own until the token expires.

The client SHALL decide by the status code first. It SHALL treat an error code that it does not know like an answer without a code.

The attempts and results of the client SHALL be recorded as a case table in `shared/fixtures/platform/`, and the client of every platform SHALL be tested against that table.

#### Scenario: Loading exchange rates

- **WHEN** the app loads exchange rates and App Check provides a token
- **THEN** one request reaches the backend, it carries the token in the `X-Firebase-AppCheck` header, and its URL contains neither the token nor any other credential

#### Scenario: Requesting an AI credential

- **WHEN** the app requests an AI credential and then exchange rates
- **THEN** the first request carries a limited-use token and the second one carries the ordinary token

#### Scenario: A later backend answers with a new error code

- **WHEN** the backend answers with status 503 and the content of `shared/backend-contract/error-unknown-code.json`
- **THEN** the caller receives the status code failure 503, the same as for an answer without content

#### Scenario: The backend rejects an old token

- **GIVEN** the token in memory is no longer accepted by the backend
- **WHEN** a request is answered with status 401 and the same request with a renewed token is answered with status 200
- **THEN** the caller receives the content of the second answer and no failure is shown

#### Scenario: App Check provides no token

- **WHEN** App Check reports that attestation is not supported while the app requests an AI credential
- **THEN** no request is sent to the backend and the caller receives an app verification failure

#### Scenario: The device is offline

- **WHEN** the app loads exchange rates without a network connection and no valid token is stored
- **THEN** the caller receives a transport failure, and the screen shows its message for a connection problem and not the message for a failed app verification

#### Scenario: The screen closes between the two attempts

- **WHEN** the first request is answered with status 401 and the caller is cancelled while the client obtains the renewed token
- **THEN** the client returns at once and no second request is sent

#### Scenario: No feature that needs the backend is used

- **WHEN** the app is launched and only orders and campaigns are used while the currency list is still current
- **THEN** no request is sent to App Check or to the backend

#### Scenario: The client of one platform treats an answer differently

- **WHEN** a case of the table expects one request and the client of a platform sends two
- **THEN** the tests of that platform fail and name the case

##### Example: attempts and results

| First answer | Answer with a renewed token | Requests sent to the backend | Result |
| ------------ | --------------------------- | ---------------------------- | ------ |
| 200 | not requested | 1 | success |
| 401 | 200 | 2 | success |
| 401 | 401 | 2 | app verification failure |
| 401 | 503 | 2 | status code failure 503 |
| 401 | no token, App Check cannot be reached | 1 | transport failure |
| 503 | not requested | 1 | status code failure 503 |
| connection lost | not requested | 1 | transport failure |
| no token, App Check cannot be reached | not requested | 0 | transport failure |
| no token, attestation not supported | not requested | 0 | app verification failure |

---
### Requirement: The attestation provider follows the build configuration

A Release build SHALL obtain App Check tokens with App Attest. A Debug build SHALL use the debug provider of App Check, because App Attest does not work in a simulator. A Release build SHALL NOT contain a way to select the debug provider, and a debug token SHALL NOT be stored in the repository, in a build setting or in the application bundle. The provider SHALL be installed before Firebase is initialised. A unit test or UI test launch SHALL initialise neither Firebase nor App Check.

On a device that does not support App Attest, the features that need the backend SHALL show their failure state, and every other feature SHALL keep working.

#### Scenario: A release build on a supported iPhone

- **WHEN** a Release build that was installed through TestFlight requests exchange rates
- **THEN** the token comes from App Attest and the production backend accepts it

#### Scenario: A debug build in a simulator

- **GIVEN** the debug token of the simulator is registered in the Firebase console
- **WHEN** a Debug build requests exchange rates
- **THEN** the token comes from the debug provider and the test backend accepts it

#### Scenario: A UI test launch

- **WHEN** the app launches in UI test mode
- **THEN** Firebase and App Check are not initialised and no attestation request is sent

---
### Requirement: The backend host is a build setting of each configuration

The app SHALL read the host name of the backend from its information property list, where the build inserts the value for the configuration: the test environment for Debug and the production environment for Release. The setting SHALL contain only a host name, SHALL come from the configuration file that is excluded from version control, and the committed template SHALL contain an obvious placeholder. When the host is missing or contains a character that is not allowed in a host name, requests SHALL fail with a transport failure without being sent, the features that need the backend SHALL show their failure state, and the ledger SHALL keep working. The upload script SHALL refuse to package a Release build whose host is missing.

#### Scenario: A fresh clone without a configured host

- **WHEN** the app is built with the committed template and launched
- **THEN** orders, campaigns and statistics work, and the exchange rate screen shows its failure state

#### Scenario: Packaging without a production host

- **WHEN** the upload script runs and the Release configuration has no backend host
- **THEN** it exits with a failure that names the setting, and no archive is created

---
### Requirement: Exchange rates and the currency list come from the backend

The app SHALL load exchange rates with `GET /v1/exchange-rates/TWD` and the currency codes with `GET /v1/currencies`, and SHALL NOT contact the exchange rate provider. It SHALL convert each rate from the decimal text of the response to a decimal value without a binary floating-point value in between. Before the conversion it SHALL check the whole text against the form that `shared/backend-contract/README.md` defines for a rate, and SHALL NOT define a form of its own. A response with another base currency, with a rate in any other form, or without `base`, `updatedAt` or `rates`, and a currency list without `codes`, SHALL be treated as a decoding failure. The app does not use `nextUpdateAt` or the `updatedAt` of the currency list, and SHALL NOT fail when they are missing. The caching rules of `currency-metadata-cache` and the expiry of the currency list after seven days SHALL stay as they are.

The exchange rate screen SHALL present `updatedAt` as the time of the rates and SHALL name `source` as their origin. `source` is an optional field: when the response has none, the screen SHALL show only the time. The app SHALL NOT show the name of an exchange rate provider that the response did not give.

#### Scenario: A rate keeps its exact value

- **WHEN** the response contains the rate `"4.7123"` for `JPY`
- **THEN** the quote calculation uses exactly 4.7123

##### Example: rate text

| Text in the response | Result |
| -------------------- | ------ |
| `4.7123` | 4.7123 |
| `0.000012` | 0.000012 |
| `4.7abc` | decoding failure |
| `04.7` | decoding failure |
| `+4.7` | decoding failure |
| `1e-5` | decoding failure |
| `0` | decoding failure |
| empty text | decoding failure |

#### Scenario: The provider has not published new rates

- **GIVEN** the backend returns rates whose `updatedAt` is two days old
- **WHEN** the exchange rate screen shows them
- **THEN** it shows the time from two days ago and not the time of the request

#### Scenario: The backend has moved to another provider

- **GIVEN** the installed app was released while the backend used `ExchangeRate-API`
- **WHEN** a response carries the `source` `Another Provider`
- **THEN** the exchange rate screen names `Another Provider` as the origin of the rates, without an app update

#### Scenario: The response names no provider

- **WHEN** a response contains rates and no `source`
- **THEN** the rates are usable, and the exchange rate screen shows their time and names no provider

#### Scenario: Observing the network traffic

- **WHEN** the exchange rate, quote and settings screens are used and the network traffic of the app is recorded
- **THEN** no request goes to a host of the exchange rate provider

---
### Requirement: Responses of a later backend stay readable

An installed app keeps calling a backend that has been extended since its release. The app SHALL therefore ignore a field that it does not know at any level of a backend response, and SHALL ignore an AI provider of the model menu that it does not support.

The tests of the app SHALL read every response sample in `shared/backend-contract/` and the version of that sample in `shared/backend-contract/future/`, and SHALL obtain the same result from both.

#### Scenario: The backend adds fields and a provider

- **WHEN** the tests read the exchange rates, the currency list, the model menu and the credential response from the samples and from their `future/` versions
- **THEN** both give the same result and no failure

#### Scenario: The published contract changes

- **WHEN** a sample in `shared/backend-contract/` changes in a way the app cannot decode
- **THEN** the unit tests of the app fail
