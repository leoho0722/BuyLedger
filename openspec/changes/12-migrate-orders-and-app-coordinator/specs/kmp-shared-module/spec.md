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
