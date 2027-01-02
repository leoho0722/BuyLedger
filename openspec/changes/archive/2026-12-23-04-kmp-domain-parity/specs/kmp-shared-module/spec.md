## Purpose

定義 `shared/` 這個 Kotlin Multiplatform Gradle build 的結構，以及 iOS App 取得與初始化它的方式：獨立建置、模組分層、只有 `:bridge` 的公開 API 與它提到的宣告對 Swift 可見、Swift Export 經 Xcode 直接整合、Koin 只透過不帶泛型的入口提供給 Swift、時間與識別碼一律注入。不涵蓋 Swift 與 Kotlin 之間型別與錯誤的互通規則 (見 `swift-export-interop`)，也不涵蓋 CI 的檢查項目 (見 `ci-guardrails`)。

## ADDED Requirements

### Requirement: Domain values and formulas live in separate modules

Shared value types and enumerations SHALL live in the `:core-model` module, and shared formulas and value transformations SHALL live in the `:domain` module, which SHALL depend only on `:core-model` among the shared modules. No declaration of `:domain` SHALL be visible to Swift, and no declaration of `:core-model` that carries a decimal value or repeats the name of an app type SHALL be visible to Swift: `:bridge` SHALL depend on both as implementation dependencies, SHALL configure `:domain` as hidden, and SHALL NOT mention such a `:core-model` declaration in its public API. Enumerations SHALL serialize to the same raw values as the corresponding Swift enumerations, and parsing an unknown raw value SHALL produce a failure that the caller handles, not a default case. A value type whose Swift counterpart accepts any string, such as `CurrencyCode`, SHALL be an open value type that keeps any value as given and SHALL NOT be an enumeration. Type and function names SHALL follow the names of the Swift implementation, adapted to Kotlin conventions.

#### Scenario: Inspecting module dependencies

- **WHEN** `./gradlew :domain:dependencies` runs inside `shared/`
- **THEN** the only shared module it lists is `:core-model`

#### Scenario: Parsing an unknown order status

- **WHEN** the raw value `archived` is parsed as an `OrderStatus`
- **THEN** the parse returns a failure that carries the raw value

#### Scenario: A currency outside the default candidates

- **WHEN** the raw value `HKD` is read as a `CurrencyCode`
- **THEN** the result is a currency code whose value is `HKD`, and no failure is reported

#### Scenario: The Swift interface after adding the domain module

- **GIVEN** `:bridge` depends on `:domain`
- **WHEN** the Swift interface check of `:bridge` runs
- **THEN** it passes, and the committed Swift interface summary contains no declaration of `:domain` or `:core-model`

### Requirement: Shared formulas take calendar and time zone as input

Shared formulas that group or filter by day, week or month, or that compare an instant with a calendar date such as a campaign's close date, SHALL receive the time zone, the first weekday and the current instant as input values, and SHALL NOT read the system time zone or the system clock. The first weekday SHALL use the Swift numbering, where 1 is Sunday and 2 is Monday. A formula whose Swift counterpart fixes the first weekday internally SHALL keep that fixed value and state it in a code comment.

#### Scenario: The same instant in two time zones

- **GIVEN** an order at `2026-11-30T17:30:00Z`
- **WHEN** the dashboard statistics are computed with `nowEpochMillis` in early December for the time zones `Asia/Taipei` and `America/Los_Angeles`
- **THEN** the order counts toward the current month in `Asia/Taipei` and toward the previous month in `America/Los_Angeles`

#### Scenario: A campaign on the day after its close date

- **GIVEN** an ongoing campaign whose close date is `2026-12-01T04:00:00Z`
- **WHEN** its automatic close is evaluated in the time zone `Asia/Taipei` at `2026-12-01T15:59:59Z` and again at `2026-12-01T16:00:00Z`
- **THEN** the campaign is still ongoing at the first instant and is closed at the second

#### Scenario: Searching for system time zone access

- **WHEN** the `commonMain` sources of `:core-model` and `:domain` are searched for `currentTimeZone`, `currentSystemDefault` and `Clock.System`
- **THEN** no match is found, because dependency registration lives only in `:bridge`

## MODIFIED Requirements

### Requirement: The Kotlin decimal normalisation matches the Swift conversion

The shared core model SHALL format a decimal value as the canonical decimal string defined by the formula parity fixtures and SHALL parse such a string back to an equal decimal value, returning no value for input that is not a canonical or plain decimal string. The Kotlin tests and the Swift tests SHALL each compare their normalised strings with the same committed fixtures, and the public API of `:bridge` SHALL NOT contain a function that exists only to compare the two implementations.

#### Scenario: Normalising the canonical examples in Kotlin and Swift

- **WHEN** the Kotlin tests and the Swift tests each normalise the canonical example values and the results in the committed fixtures
- **THEN** both produce byte-identical strings

##### Example: shared normalisation results

| Input string | Normalised |
| ------------ | ---------- |
| 100.00 | 100 |
| -0.50 | -0.5 |
| 0.000 | 0 |
| 1234567.891 | 1234567.891 |
| 1,5 | no value |
