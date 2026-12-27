# network-error-handling Specification

## Purpose

TBD - created by archiving change 'networking-tests-and-resilience'. Update Purpose after archive.

## Requirements

### Requirement: Error messages never carry credentials

An error surfaced from the networking layer SHALL NOT include a request URL, a header value, or any other text that can contain a credential of a provider or an App Check token. When the configured backend host is missing or contains a character that is not allowed in a host name, the reported message SHALL describe the failure without reproducing the configured value or an address composed from it.

#### Scenario: An invalid backend host is rejected without showing it

- **WHEN** the configured backend host contains a space, a slash or a control character and a request is made
- **THEN** no request is sent, and the reported error states that the request could not be constructed and contains no part of the configured value

#### Scenario: No error path reproduces a key

- **WHEN** the networking layer's error construction sites are inspected
- **THEN** none of them interpolates a URL, a header value, or a configuration value into the message

---
### Requirement: Every error category has a defined boundary and is covered by tests

The networking layer SHALL classify the failures of a backend request into transport failure, non-success status code, decoding failure, and app verification failure. The categories service-reported business error, quota exhaustion, invalid credential, and denied permission SHALL be used only for failures that the AI provider reports through the chat client, and a backend request SHALL NOT produce them. An invalid credential and a denied permission SHALL stay separate categories, because only the first one is answered by requesting another issued credential. A failure of a backend request SHALL be classified by its status code before its body is read, because an answer of the API gateway does not carry the error format of the backend. An error that a platform implementation raises outside these categories SHALL be reported to the shared code as an unclassified failure. It SHALL NOT be reported as a service-reported business error with an invented code, and the requesting screen SHALL leave its loading state and show a message for it. Each category SHALL have at least one test that drives the layer into it and asserts the resulting classification, so that a change to the mapping cannot pass silently.

#### Scenario: A non-success status code is classified as such

- **WHEN** the service returns a status code outside the success range other than 401
- **THEN** the failure is classified as a status-code failure carrying that code

#### Scenario: An answer without the backend's error format

- **WHEN** the API gateway answers with status 429 and a body that is not in the error format of the backend
- **THEN** the failure is classified as a status-code failure carrying 429

#### Scenario: A malformed payload is classified as a decoding failure

- **WHEN** the service returns a success status with a payload that does not match the expected shape
- **THEN** the failure is classified as a decoding failure

#### Scenario: The app cannot be verified

- **WHEN** App Check provides no token although its server can be reached, or the backend answers with status 401 to the renewed token
- **THEN** the failure is classified as an app verification failure

#### Scenario: Failures of the AI provider keep their categories

- **WHEN** the chat client reports an invalid key, a denied permission, an exhausted quota, or a rejected request
- **THEN** the failure is classified as invalid credential, denied permission, quota exhaustion, or service error with its short code

#### Scenario: A platform implementation raises an unexpected error

- **WHEN** the platform implementation of the exchange rate capability raises an error that is not one of the categories
- **THEN** the shared code reports an unclassified failure, and the exchange rate screen and the quote screen stop loading and show their general failure message without an error code

##### Example: error classification

| Source | Condition | Classification |
| ------ | --------- | -------------- |
| backend request | transport failure before a response | transport |
| backend request | App Check states that its server cannot be reached | transport |
| backend request | App Check provides no token for another reason | app verification |
| backend request | status 401 for the first token and for the renewed token | app verification |
| backend request | any other status code outside the success range | status code |
| backend request | success status, payload shape mismatch | decoding |
| AI provider | invalid key | invalid credential |
| AI provider | permission denied | denied permission |
| AI provider | quota exceeded | quota |
| AI provider | rejected request | service error carrying the code |
| any platform capability | an error outside the categories above | unclassified |

---
### Requirement: Request construction preserves its contract

The networking layer SHALL assemble each outbound `URLRequest` with the caller-specified HTTP method, headers, body, and timeout. Tests SHALL inspect the request received by the injected data client and assert those fields.

#### Scenario: Request assembly preserves caller inputs

- **WHEN** the client for backend requests sends a POST request with a JSON body
- **THEN** the injected data client receives a request with the address composed from the host and the path, the method, the App Check token and content-type headers, the same body, and a timeout of 15 seconds

---
### Requirement: The absence of retry is stated rather than implied

The networking layer SHALL NOT describe a retry policy it does not implement. Documentation SHALL state plainly that a failed request is surfaced to the caller without an automatic retry, and SHALL name the single exception: a backend request that is answered with status 401 is sent once more with a renewed App Check token. A reader SHALL NOT be able to mistake an intention for a behaviour.

#### Scenario: Documentation matches behaviour

- **WHEN** the error classification's documentation is read
- **THEN** it states that no automatic retry is performed except the single one after status 401, rather than describing which categories would be retried

#### Scenario: A failure reaches the caller unretried

- **WHEN** a transport failure or a status code other than 401 occurs
- **THEN** the failure is surfaced to the caller without a second attempt

---
### Requirement: Networking errors carry the source failure without exposing it to the user

The networking error type SHALL NOT conform to Equatable. Categories that wrap a framework failure, namely transport failure and decoding failure, SHALL carry that failure under an underlying label whose type is constrained to Error and Sendable, instead of a reconstructed message string. An app verification failure SHALL carry the failure that App Check reported in the same way, and SHALL carry no underlying failure when the backend rejected the renewed token. A framework error SHALL be bridged to NSError when it is wrapped, so that its domain, code, and user info survive the boundary. Every failure this layer wraps originates in a framework, so this layer has no unbridged case. Categories that carry only classification data, namely status code, service-reported code, quota exhaustion, and invalid credential, SHALL keep their existing payloads, and denied permission SHALL carry no payload. The underlying error SHALL be available for logging and diagnostics only; any text shown to the user SHALL be produced by the feature layer and SHALL remain subject to the existing rule that error text never carries a request URL, a header value, or a configuration value.

#### Scenario: A transport failure keeps the framework error

- **WHEN** a request fails before a response arrives
- **THEN** the thrown transport failure carries the bridged error the URL loading system reported

##### Example: Request times out

- **GIVEN** the URL loading system reports a timeout in the `NSURLErrorDomain` domain
- **WHEN** the networking layer maps the failure
- **THEN** the thrown transport failure carries an underlying error whose domain is `NSURLErrorDomain` and whose code is the reported timeout code

#### Scenario: A decoding failure keeps the decoding error

- **WHEN** a success status returns a payload that does not match the expected shape
- **THEN** the thrown decoding failure carries the bridged decoding error raised while decoding

##### Example: Missing required field

- **GIVEN** decoding a rates payload fails because a required key is absent
- **WHEN** the networking layer maps the failure
- **THEN** the thrown decoding failure carries an underlying error whose localized description is the one the decoder produced

#### Scenario: An app verification failure keeps the App Check error

- **WHEN** App Check reports that attestation is not supported on the device
- **THEN** the thrown app verification failure carries the bridged error with the domain and the code that App Check reported

#### Scenario: User-facing text is unaffected by the wrapped error

- **WHEN** a feature presents a networking failure to the user
- **THEN** the presented text comes from the feature's own message mapping
- **AND** the text contains no part of the request address, no header value, and no configuration value

#### Scenario: Callers distinguish categories by pattern matching

- **WHEN** a caller or a test needs to tell one failure category from another
- **THEN** it matches the case rather than comparing two whole error values
