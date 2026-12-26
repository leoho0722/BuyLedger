## MODIFIED Requirements

### Requirement: Shared Kotlin code is a standalone Gradle build under shared

The shared Kotlin Multiplatform code SHALL live in a Gradle build whose root is `shared/`, with its own settings file, Gradle wrapper and version catalog, and SHALL NOT require any Gradle file at the repository root. Every module SHALL declare the `iosArm64` and `iosSimulatorArm64` targets unless it is used only by the Android app, and SHALL declare the Android library target unless it is used only by the iOS app. Project dependencies between shared modules SHALL follow the layers of the module table below: a module SHALL depend only on modules of a lower layer, and the build SHALL fail when a module declares a project dependency that the table does not allow. The Kotlin version SHALL be pinned to an exact 2.5.x patch release in the version catalog. A deployable app that uses the shared code SHALL include it as a composite build.

#### Scenario: Building the shared code from a clean clone

- **WHEN** `./gradlew check` runs inside `shared/` of a clean clone with the pinned JDK installed
- **THEN** every module compiles for all declared targets and its Android host and iOS simulator tests pass

#### Scenario: Looking for Gradle files at the repository root

- **WHEN** the repository root is listed
- **THEN** it contains no `settings.gradle.kts`, `build.gradle.kts` or `gradlew`

#### Scenario: A module depends on a higher layer

- **WHEN** `:domain` declares a project dependency on `:data`
- **THEN** the shared build fails and names the dependency that the module table does not allow

##### Example: shared module table

| Layer | Module | Added by | Targets | Allowed project dependencies |
| ----- | ------ | -------- | ------- | ---------------------------- |
| 0 | `:core-model` | `02-kmp-shared-skeleton` | iOS, Android | none |
| 1 | `:domain` | `04-kmp-domain-parity` | iOS, Android | `:core-model` |
| 1 | `:capabilities` | `10-migrate-leaf-features` | iOS, Android | `:core-model` |
| 1 | `:interop-probe` | `03-swift-export-interop-spike` | iOS | `:core-model` |
| 2 | `:data` | `05-shared-ledger-database` | iOS, Android | layers 0 and 1, except `:interop-probe` |
| 3 | `:migration` | `06-legacy-store-import` | iOS | layers 0 to 2, except `:interop-probe` |
| 3 | `:presentation` | `09-shared-store-core-and-pilot` | iOS, Android | layers 0 to 2, except `:interop-probe` |
| 3 | `:debug-support` | `12-migrate-orders-and-app-coordinator` | iOS, Android | layers 0 to 2, except `:interop-probe` |
| 3 | `:network` | `15-android-feature-screens` | Android | layers 0 to 2, except `:interop-probe` |
| 4 | `:bridge` | `02-kmp-shared-skeleton` | iOS, Android | every other module, each from the source set of a platform that the module targets; `:interop-probe` and `:debug-support` only in Debug builds |

### Requirement: Only the bridge module is visible to Swift

The iOS app SHALL consume the shared code through the Swift Export output of the `:bridge` module, whose Swift module name is `BuyLedgerShared`. The declarations visible to Swift SHALL be the public API of `:bridge` and the declarations of other shared modules that this API mentions, directly or through another visible declaration. A visible declaration of another module SHALL stay in that module, and Swift code that uses it SHALL import the Swift module generated for it, whose name SHALL be `BuyLedgerShared` followed by the name of the shared module. The `:bridge` module SHALL depend on the other shared modules as implementation dependencies, so that a declaration that its public API does not mention is not exported. `:domain` and every third-party library that `:bridge` declares as a dependency, other than the coroutines library, SHALL be configured as hidden, and no visible declaration SHALL mention a type of a hidden module or of a library that reaches `:bridge` transitively. The boundary rules of `swift-export-interop` SHALL apply to every visible declaration, whichever module declares it. Declarations that exist only for Debug builds, such as the interop probe, SHALL become visible only through Debug-only sources of `:bridge`.

A check in the shared build, which runs without Xcode, SHALL fail when any Swift module generated from a shared module declares `BigDecimal`, `StateFlow`, `SharedFlow`, a Kotlin array, a type that has lost its generic argument, or a list, set, map or `Flow` whose element, key or value is an enum, and SHALL fail when the public API causes a Swift module to be generated for a library other than the Kotlin standard library and the coroutines library. A summary that covers every generated Swift module SHALL be committed and SHALL be generated without Debug-only declarations, so that a change of the generated interface, including one caused by a Kotlin upgrade, appears as a diff in review. For the Kotlin standard library and the coroutines library the summary SHALL list only the names of the types, because their members do not depend on this project.

#### Scenario: A domain type is used by a hidden module only

- **GIVEN** `:domain` declares a public class with a `BigDecimal` property
- **WHEN** the app is built
- **THEN** the class does not appear in the generated Swift interface, and the interface check passes

#### Scenario: The bridge API mentions an interface of another module

- **GIVEN** `:capabilities` declares an interface and a data class, and a public function of `:bridge` takes the interface as a parameter
- **WHEN** the app is built
- **THEN** both types are available to Swift code that imports `BuyLedgerSharedCapabilities`, and the committed summary lists them under that module

#### Scenario: A declaration that the bridge API does not mention

- **GIVEN** `:core-model` declares the public object `CanonicalDecimal`, and no public declaration of `:bridge` mentions it
- **WHEN** the interface summary is generated
- **THEN** the summary contains no declaration named `CanonicalDecimal`

#### Scenario: A bridge declaration exposes a decimal type

- **WHEN** a public function of `:bridge` returns a `BigDecimal`, or returns a class of another module that has a `BigDecimal` property
- **THEN** the interface check fails and names the module and the declaration

#### Scenario: A bridge declaration exposes a third-party type

- **WHEN** a public function of `:bridge` returns a type of a dependency injection library
- **THEN** the interface check fails and names the Swift module generated for that library

#### Scenario: A declaration exposes a Kotlin array or a shared flow

- **WHEN** a Swift-visible declaration has a parameter or return value of a Kotlin array type, or returns a `SharedFlow`
- **THEN** the interface check fails and names the module and the declaration

#### Scenario: A declaration exposes a collection of enum values

- **WHEN** a Swift-visible declaration has a parameter, property or return value that is a list, set, map or `Flow` of an exported enum
- **THEN** the interface check fails and names the module and the declaration, because Swift terminates the app when it reads such a collection
- **AND** the check passes when the elements are instances of a data class that holds the enum value

#### Scenario: Running the interface check outside Xcode

- **WHEN** `./gradlew check` runs inside `shared/` from a terminal or a continuous integration job without the Xcode build environment
- **THEN** the interface check generates the Swift interface and compares it with the committed summary

#### Scenario: Upgrading Kotlin changes the generated interface

- **WHEN** a pull request raises the pinned Kotlin version, and the declarations generated for a shared module or the types generated for the Kotlin standard library change
- **THEN** the committed interface summary differs from the regenerated one and the check fails until the pull request commits the new summary

### Requirement: Domain values and formulas live in separate modules

Shared value types and enumerations SHALL live in the `:core-model` module, and shared formulas and value transformations SHALL live in the `:domain` module, which SHALL depend only on `:core-model` among the shared modules. No declaration of `:domain` SHALL be visible to Swift, and no declaration of `:core-model` that carries a decimal value SHALL be visible to Swift: `:bridge` SHALL depend on both as implementation dependencies, SHALL configure `:domain` as hidden, and no visible declaration SHALL mention a `:core-model` declaration that carries a decimal value. Any other declaration of `:core-model` that a visible declaration mentions, such as the `OrderStatus` enumeration, SHALL be visible in the Swift module `BuyLedgerSharedCoreModel` and MAY repeat the name of an app type, as defined by `swift-export-interop`. Enumerations SHALL serialize to the same raw values as the corresponding Swift enumerations, and parsing an unknown raw value SHALL produce a failure that the caller handles, not a default case. A value type whose Swift counterpart accepts any string, such as `CurrencyCode`, SHALL be an open value type that keeps any value as given and SHALL NOT be an enumeration. Type and function names SHALL follow the names of the Swift implementation, adapted to Kotlin conventions.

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
- **THEN** it passes, and the committed Swift interface summary contains no declaration of `:domain` and no declaration of `:core-model` that carries a decimal value




---

### Requirement: Shared formulas take calendar and time zone as input

Shared formulas that group or filter by day, week or month, or that compare an instant with a calendar date such as a campaign's close date, SHALL receive the time zone, the first weekday and the current instant as input values, and SHALL NOT read the system time zone or the system clock. The first weekday SHALL use the Swift numbering, where 1 is Sunday and 2 is Monday. The order heatmap SHALL start every week on Monday regardless of the given first weekday. A formula that fixes the first weekday in this way SHALL ignore the given first weekday and SHALL state the fixed day in a code comment.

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
