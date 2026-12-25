# backend-exchange-rates Specification

## Purpose

規範後端如何向匯率服務更新匯率與幣別清單、如何保存，以及如何提供給 App。不涵蓋 App 端的快取與空狀態 (見 `currency-metadata-cache` 與 `content-truthfulness`)，也不涵蓋呼叫者驗證與錯誤格式 (見 `backend-api-access`)。

## Requirements

### Requirement: Exchange rates are refreshed on a schedule and never by an app request

A scheduled function SHALL be the only component that calls the exchange rate provider. An app request SHALL only read stored data, so that the number of provider calls does not depend on the number of users and the provider key stays with the scheduled function. On each run the function SHALL request new rates for a base currency only when no rates are stored for it, the stored `nextUpdateAt` has passed or the stored rates were published more than 48 hours ago, and SHALL request the currency list only when none is stored or the stored list is older than 24 hours. Each run SHALL call the provider at most once per base currency and once for the currency list. The base currencies SHALL come from one list in the source, which contains only `TWD`.

The provider key SHALL be sent in the `Authorization` header and SHALL NOT appear in a URL.

A deployment SHALL be able to start a run that calls the provider even though the stored data are current, because a run that makes no call proves nothing about the key. Such a run SHALL read the provider key from the secret store again and SHALL report the version identifier of the stored secret that it used, so that the deployment knows whether the key it has just written was the one that worked. An app request SHALL NOT be able to start any run.

#### Scenario: The stored rates are still current

- **GIVEN** the stored rates for `TWD` have a `nextUpdateAt` that is three hours ahead, and the currency list was stored five hours ago
- **WHEN** the scheduled function runs
- **THEN** it does not call the provider and leaves the stored data unchanged

##### Example: which provider calls a run makes

| Stored rates | Stored currency list | Calls |
| ------------ | -------------------- | ----- |
| none | none | rates and currency list |
| `nextUpdateAt` one second ago | 5 hours old | rates |
| `nextUpdateAt` in 3 hours | 25 hours old | currency list |
| `nextUpdateAt` in 3 hours | 5 hours old | none |
| `nextUpdateAt` in the future, published 49 hours ago | 1 hour old | rates |
| `nextUpdateAt` in 3 hours | 5 hours old, in a run started by a deployment | rates and currency list |

#### Scenario: The next update time is far in the future

- **GIVEN** the stored rates for `TWD` were published 49 hours ago and their `nextUpdateAt` is wrong by a thousand years
- **WHEN** the scheduled function runs
- **THEN** it requests new rates from the provider

#### Scenario: Many users open the exchange rate screen

- **WHEN** one thousand app requests read the exchange rates within one minute
- **THEN** no request to the provider is made

---
### Requirement: A failed refresh keeps the stored data

When a refresh fails, or the provider returns a response that is incomplete, the stored data SHALL stay unchanged and the run SHALL end as failed, so that monitoring can see it. A response is incomplete when its result is not `success`, its base currency differs from the requested one, it contains no usable rate or no currency, or its publication time is missing or more than one hour in the future, which means that the provider changed the unit or the format of its times. A failure of one of the two provider calls SHALL NOT prevent the other from being stored.

A failed run SHALL report for each provider call its failure category and whether stored data exist for it, so that a deployment can tell an outage of the provider from a fault in the configuration or the code of the backend.

#### Scenario: The provider reports an exhausted quota

- **GIVEN** rates published yesterday are stored
- **WHEN** the scheduled function runs and the provider answers with the error `quota-reached`
- **THEN** the stored rates of yesterday stay available with their original publication time, and the run ends as failed with the category `quota-reached` and the statement that stored rates exist

##### Example: failure categories

| Cause | Category |
| ----- | -------- |
| no connection, a timeout, or a status of 500 or above | `provider-unavailable` |
| the provider error `quota-reached` | `quota-reached` |
| the provider error `invalid-key` or `inactive-account` | `key-rejected` |
| an incomplete response, or any other provider error | `unusable-response` |
| the secret store cannot be read, or the table cannot be read or written | `internal` |

#### Scenario: The currency list is empty

- **WHEN** the provider answers the currency list request with `success` and no currency
- **THEN** the previously stored currency list stays unchanged and the run ends as failed

---
### Requirement: The rates route returns stored rates with their publication time

`GET /v1/exchange-rates/{base}` SHALL return the stored rates for the base currency together with `updatedAt`, the publication time that the provider reported, and `nextUpdateAt`, the time at which the backend expects new rates, both in Unix seconds, and with `source`, the name of the provider that the rates came from. `source` SHALL be stored together with the rates, SHALL be documented as optional, and is meant to be shown to the user, so that an installed app names the right provider after the backend has moved to another one. Rates older than their `nextUpdateAt` SHALL still be returned with their original `updatedAt`, so that the app shows how old they are. A base currency that is not served SHALL be answered with status 404 and the code `unsupported_base`. When nothing is stored yet, the route SHALL answer with status 503 and the code `rates_unavailable` and SHALL NOT return a substitute rate.

#### Scenario: Reading the rates for TWD

- **GIVEN** the stored rates for `TWD` were published at 1766534401
- **WHEN** the app requests `GET /v1/exchange-rates/TWD`
- **THEN** the response has status 200, `base` is `TWD`, `updatedAt` is 1766534401, `source` is `ExchangeRate-API`, and `rates` contains one entry per currency for which the provider returned a usable rate

#### Scenario: Requesting another base currency

- **WHEN** the app requests `GET /v1/exchange-rates/USD`
- **THEN** the response has status 404 and the code `unsupported_base`, and no cross rate is computed

#### Scenario: The provider has been failing for two days

- **GIVEN** the last successful refresh stored rates published two days ago
- **WHEN** the app requests the rates
- **THEN** the response has status 200 and `updatedAt` is the time of two days ago

#### Scenario: Nothing has been stored yet

- **WHEN** the app requests the rates before the first successful refresh
- **THEN** the response has status 503 and the code `rates_unavailable`

---
### Requirement: Rates keep the exact decimal text of the provider

A rate SHALL be stored and returned as the decimal text that the provider sent, as a JSON string. The backend SHALL NOT convert a rate to a binary floating-point value at any step, because a converted rate changes the suggested price of a quote.

The text SHALL have exactly one form, which `shared/backend-contract/README.md` SHALL define for all clients: 1 to 15 digits without a leading zero, or the single digit `0`, optionally followed by a decimal point and 1 to 20 digits. The value SHALL be greater than zero, and the text SHALL NOT contain a sign, an exponent, a grouping separator or white space. A number that the provider writes with an exponent SHALL be rewritten in this form by moving the decimal point within the text.

A rate that is not usable, because it is zero, negative or does not fit this form after the rewriting, SHALL be left out, and its currency code SHALL be logged. The other rates of the same response SHALL still be stored, because one rarely used currency is no reason to stop updating all of them.

#### Scenario: A rate without an exact binary form

- **GIVEN** the provider returns `4.7123` for `JPY`
- **WHEN** the app reads the rates
- **THEN** the value for `JPY` is the string `4.7123`

##### Example: provider number to returned text

| Provider JSON number | Returned string |
| -------------------- | --------------- |
| `4.7123` | `4.7123` |
| `1` | `1` |
| `0.03174` | `0.03174` |
| `1262.0500` | `1262.0500` |
| `1.2e-5` | `0.000012` |
| `3.5E2` | `350` |

#### Scenario: One rate is not usable

- **WHEN** the provider returns `0` for one currency and usable rates for all others
- **THEN** the response of the route contains every other currency and not that one, the code of that currency is in the log, and the run ends as successful

---
### Requirement: The currency list is served from stored data

`GET /v1/currencies` SHALL return the stored currency codes in ascending order together with `updatedAt`, the time at which the list was obtained, in Unix seconds. When no list is stored yet, the route SHALL answer with status 503 and the code `rates_unavailable` and SHALL NOT return a list from the source code.

#### Scenario: Reading the currency list

- **GIVEN** the stored list contains `USD`, `AED` and `TWD`
- **WHEN** the app requests `GET /v1/currencies`
- **THEN** the response has status 200 and `codes` is `["AED", "TWD", "USD"]`

#### Scenario: No list has been stored yet

- **WHEN** the app requests the currency list before the first successful refresh
- **THEN** the response has status 503 and the code `rates_unavailable`
