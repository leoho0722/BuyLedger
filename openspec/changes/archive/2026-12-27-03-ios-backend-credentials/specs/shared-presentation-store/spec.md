## MODIFIED Requirements

### Requirement: Platform capabilities reach shared stores through platform interfaces

Shared stores SHALL obtain exchange rates, the currency catalog, AI summary text, the credentials and the model menu that the backend provides, stored preferences, biometric authentication, the ledger calendar and app environment events only through capability interfaces that are declared in a shared capability module, which does not depend on the presentation module, and that each platform supplies. A capability whose result requires waiting SHALL be a `suspend` member that returns the result. A capability that delivers several values, such as AI summary text or environment events, SHALL be a `suspend` member that receives a push object provided by the shared code, and a platform implementation SHALL NOT construct or return a Kotlin `Flow`. A platform implementation SHALL return promptly after its call is cancelled, because the shared code waits for it, and the shared code SHALL discard a value that arrives after the cancellation. Every failure SHALL be delivered as a value with the existing error categories.

#### Scenario: Cancelling an AI summary

- **GIVEN** an AI summary is streaming into the summary screen
- **WHEN** the user closes the screen
- **THEN** the store cancels its side effect, the platform implementation is cancelled and stops its request, and no further chunk updates the state

#### Scenario: A network failure while loading rates

- **WHEN** the exchange rate provider reports a network failure
- **THEN** the store shows the same failure state that the screen showed before the migration

#### Scenario: The network module implements a capability

- **WHEN** the Android network module implements the exchange rate capability
- **THEN** it depends on the capability module and not on the presentation module

### Requirement: Rules behind platform capabilities live in shared code or in a shared case table

A rule that decides a stored value or a shown result SHALL be implemented in shared code, and the capability interface SHALL expose only the raw platform capability; this covers the preference rules of `app-settings`, the time limits, truncation and model selection of `ai-order-summary`, and the lifetime, sharing and replacement of an issued credential in `api-key-handling`. A rule that stays inside a platform implementation, such as the exchange rate and currency catalog caching of `currency-metadata-cache`, the attempts of a backend request in `backend-client-access` and the error categories of `network-error-handling`, including the failures of the AI provider, SHALL be listed in the shared documentation and recorded as a case table that every platform implementation is tested against. The test SHALL run the implementation that the platform supplies to the shared code, so that the conversion into the shared failure categories is part of what the table checks. An exchange rate SHALL cross the capability interface as the decimal text of the response and SHALL NOT pass through a binary floating-point value, and the case table SHALL contain a rate for which such a conversion gives a different value. A credential SHALL reach a platform capability only inside a request built in a side effect and SHALL NOT appear in store state or outputs. A credential SHALL enter a store only as the masking value type inside the single intent that saves a key the user typed, and SHALL print as a masked value.

#### Scenario: An AI summary times out with partial text

- **GIVEN** the generator has delivered part of a summary
- **WHEN** the time limit passes before the generator completes
- **THEN** the shared store keeps the text, shows the truncation message and cancels the generation, and the platform implementation only delivered chunks

#### Scenario: Testing an Android currency catalog implementation

- **WHEN** the Android currency catalog implementation is tested
- **THEN** it passes the case table recorded from the Swift service, including the case in which an empty response keeps the cached list

#### Scenario: A wrong conversion into the shared categories

- **GIVEN** a platform reports a decoding failure of the exchange rate service to the shared code as a transport failure
- **WHEN** the exchange rate case table is run against the capability that the platform supplies
- **THEN** the test fails

#### Scenario: Both platforms classify an answer of the AI provider

- **WHEN** the iOS and the Android implementation of the AI summary capability receive the same recorded answer of the AI provider, such as status 403 with a permission error
- **THEN** both report the failure category that the case table states

#### Scenario: Testing an Android backend client

- **WHEN** the Android client for backend requests is tested
- **THEN** it passes the case table that the Swift client passes, including the case in which status 401 is answered by one more request with a renewed token

#### Scenario: An issued credential that is about to end

- **GIVEN** the shared code holds a credential that ends in 59 seconds
- **WHEN** a summary is requested
- **THEN** the shared code decides to request a new one, and the platform implementation only sends the request and opens the answer

#### Scenario: An issued credential in a test failure

- **WHEN** a shared store test fails while an AI summary request carries an issued credential
- **THEN** the failure output shows the masked value and not the credential
