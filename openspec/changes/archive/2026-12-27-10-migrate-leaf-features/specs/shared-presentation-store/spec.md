## Purpose

定義共用表現層 Store 的行為規則、給 Swift 的外觀類別與宿主、Store 的壽命、輸入文字與焦點的分界、平台能力的介面、測試方式，以及 Phase 4 期間 Kotlin Store 與 TCA 共存的方式。不涵蓋 Swift 與 Kotlin 之間的型別互通細節 (見 `swift-export-interop`)、資料變更序號與共用查詢 (見 `shared-ledger-database`)，也不涵蓋畫面的設計系統 (見 `leokit-adoption`)。

## ADDED Requirements

### Requirement: Platform capabilities reach shared stores through platform interfaces

Shared stores SHALL obtain exchange rates, the currency catalog, AI summary text, built-in credentials, stored preferences, biometric authentication, the ledger calendar and app environment events only through capability interfaces that are declared in a shared capability module, which does not depend on the presentation module, and that each platform supplies. A capability whose result requires waiting SHALL be a `suspend` member that returns the result. A capability that delivers several values, such as AI summary text or environment events, SHALL be a `suspend` member that receives a push object provided by the shared code, and a platform implementation SHALL NOT construct or return a Kotlin `Flow`. A platform implementation SHALL return promptly after its call is cancelled, because the shared code waits for it, and the shared code SHALL discard a value that arrives after the cancellation. Every failure SHALL be delivered as a value with the existing error categories.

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

### Requirement: User preferences keep their keys and formats

The preference rules (key names, default values, the stored form of a model that equals the provider default, and the handling of a missing provider) SHALL be implemented once in shared code over a key-value platform storage. The iOS storage SHALL read and write the same seven user defaults keys with the same value formats as the existing settings service, so that a build from before the migration reads preferences written after it. While the Swift settings service still serves TCA features, a case table recorded from that service SHALL be verified against both the service and the shared rules. The monthly profit goal SHALL round-trip between the shared decimal value and the stored value without change for `0`, `12345.67` and `10000000`. While TCA features and shared stores coexist, a preference written by either side SHALL reach the readers on the other side without a relaunch.

#### Scenario: Changing the default currency

- **WHEN** the user changes the default currency on the migrated settings screen
- **THEN** the stored user defaults value equals the value the previous settings screen would have written

#### Scenario: Changing the monthly goal on the TCA settings screen

- **GIVEN** the dashboard is backed by a shared store and the settings screen is still a TCA feature
- **WHEN** the user changes the monthly profit goal on the settings screen
- **THEN** the dashboard shows the new goal without a relaunch

### Requirement: Date-dependent shared stores follow the device calendar and environment events

A shared store that computes values from the current date SHALL read the current time from an injected clock and the ledger calendar from the calendar capability at each computation, and SHALL recompute when the app returns to the foreground or the platform reports a significant time change. The ledger calendar SHALL use the Gregorian calendar with the device time zone and first weekday.

#### Scenario: Returning to the app on a new day

- **GIVEN** the dashboard was last computed on the last day of a month
- **WHEN** the app returns to the foreground on the first day of the next month
- **THEN** the dashboard recomputes and shows the figures of the new month

#### Scenario: Changing the time zone

- **WHEN** the user changes the device time zone and the platform reports a significant time change
- **THEN** the insights screen recomputes with the new time zone at once

### Requirement: Rules behind platform capabilities live in shared code or in a shared case table

A rule that decides a stored value or a shown result SHALL be implemented in shared code, and the capability interface SHALL expose only the raw platform capability; this covers the preference rules of `app-settings` and the time limit, truncation and credential lookup of `ai-order-summary`. A rule that stays inside a platform implementation, such as the exchange rate and currency catalog caching of `currency-metadata-cache` and the error categories of `network-error-handling`, SHALL be listed in the shared documentation and recorded as a case table that every platform implementation is tested against. An exchange rate SHALL cross the capability interface as the decimal text of the response and SHALL NOT pass through a binary floating-point value, and the case table SHALL contain a rate for which such a conversion gives a different value. A credential SHALL reach a platform capability only inside a request built in a side effect and SHALL NOT appear in store state or outputs. A credential SHALL enter a store only as the masking value type inside the single intent that saves a key the user typed, and SHALL print as a masked value.

#### Scenario: An AI summary times out with partial text

- **GIVEN** the generator has delivered part of a summary
- **WHEN** the time limit passes before the generator completes
- **THEN** the shared store keeps the text, shows the truncation message and cancels the generation, and the platform implementation only delivered chunks

#### Scenario: Testing an Android currency catalog implementation

- **WHEN** the Android currency catalog implementation is tested
- **THEN** it passes the case table recorded from the Swift service, including the case in which an empty response keeps the cached list

#### Scenario: A built-in key in a test failure

- **WHEN** a shared store test fails while an AI summary request carries a built-in key
- **THEN** the failure output shows the masked value and not the key
