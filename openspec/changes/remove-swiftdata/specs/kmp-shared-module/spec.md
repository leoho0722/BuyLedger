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
| 3 | `:presentation` | `09-shared-store-core-and-pilot` | iOS, Android | layers 0 to 2, except `:interop-probe` |
| 3 | `:debug-support` | `12-migrate-orders-and-app-coordinator` | iOS, Android | layers 0 to 2, except `:interop-probe` |
| 3 | `:network` | `15-android-feature-screens` | Android | layers 0 to 2, except `:interop-probe` |
| 4 | `:bridge` | `02-kmp-shared-skeleton` | iOS, Android | every other module, each from the source set of a platform that the module targets; `:interop-probe` and `:debug-support` only in Debug builds |

---
### Requirement: Swift reaches the dependency container only through non-generic entry functions

Swift code SHALL initialise the app-wide shared dependency container only by calling the exported `initKoin` entry function, once per process, from the app entry point before any shared object is used. Swift code SHALL obtain shared objects only through exported accessor functions or accessor members of an exported environment object, none of which takes a generic parameter. Tests that need their own shared state SHALL create an isolated environment through an exported entry function that builds a separate container, and SHALL NOT replace or reset the app-wide container. No Koin type, `KoinComponent` conformance or generic `get` call SHALL appear in Swift source. A second call to `initKoin` SHALL NOT terminate the process and SHALL report the misuse through a result value.

#### Scenario: App launch

- **WHEN** the app launches in its normal mode
- **THEN** `initKoin` runs exactly once before the shared database is opened

#### Scenario: Scanning Swift sources for container types

- **WHEN** the Swift sources of the app and its tests are searched for identifiers that start with `Koin`, for `import` of a Koin module and for `get<`
- **THEN** no match is found outside comments, and the entry function `initKoin` is the only identifier that contains the name of the container library

#### Scenario: Calling the entry function twice

- **WHEN** a test calls `initKoin` a second time in the same process
- **THEN** the call returns a failure result and the process keeps running

#### Scenario: The test bundle calls the entry function after the app code

- **GIVEN** app code of the host app has created the app-wide container
- **WHEN** the unit test bundle calls `initKoin` in the same process
- **THEN** the call reports that the container already exists, which shows that both use the same copy of the Kotlin runtime

#### Scenario: Two tests need different clocks

- **GIVEN** two isolated environments created with fixed clocks at different instants
- **WHEN** a test reads the current time through each environment
- **THEN** each environment returns its own instant, the app-wide container is unaffected, and no singleton is shared between the containers
