# kmp-shared-module Specification

## Purpose

定義 `shared/` 這個 Kotlin Multiplatform Gradle build 的結構，以及 iOS App 取得與初始化它的方式：獨立建置、模組分層、只有 `:bridge` 的公開 API 與它提到的宣告對 Swift 可見、Swift Export 經 Xcode 直接整合、Koin 只透過不帶泛型的入口提供給 Swift、時間與識別碼一律注入。不涵蓋 Swift 與 Kotlin 之間型別與錯誤的互通規則 (見 `swift-export-interop`)，也不涵蓋 CI 的檢查項目 (見 `ci-guardrails`)。

## Requirements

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
| 3 | `:network` | `15-android-feature-screens` | Android | layers 0 to 2, except `:interop-probe` |
| 4 | `:bridge` | `02-kmp-shared-skeleton` | iOS, Android | every other module, each from the source set of a platform that the module targets; `:interop-probe` only in Debug builds |


<!-- @trace
source: 02-kmp-shared-skeleton
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - README.md
  - apps/ios/BuyLedger.xcodeproj/project.xcproj
  - apps/ios/BuyLedger/App/AppLaunchConfigurator.swift
  - apps/ios/BuyLedger/App/BuyLedgerApp.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - apps/ios/README.md
  - apps/ios/scripts/embed-kotlin-shared.sh
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/CoreModule.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedKoin.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedStartResult.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEnvironment.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/settings.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.shared-module.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftDeclarations.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTasks.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CanonicalDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/IdGenerator.kt
  - shared/gradle.properties
  - shared/gradle/gradle-daemon-jvm.properties
  - shared/gradle/libs.versions.toml
  - shared/gradle/wrapper/gradle-wrapper.jar
  - shared/gradle/wrapper/gradle-wrapper.properties
  - shared/gradlew
  - shared/gradlew.bat
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/androidHostTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleVerifyTest.kt
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleTest.kt
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ModuleLayersTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftDeclarationsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CanonicalDecimalTest.kt
-->

---
### Requirement: Every iOS build embeds the Swift Export output of the shared build

The iOS app target SHALL run the `embedSwiftExportForXcode` task of the `:bridge` module in a build phase that executes before its Swift sources compile, so every build, including the host app of unit and UI tests, compiles against the current shared code. The build phase SHALL declare no input or output file lists, so that Xcode runs it on every build and Gradle alone decides whether the shared code needs to be rebuilt. The app target SHALL link only the Swift Export output and SHALL NOT also link an Objective-C exported framework of the same Kotlin code, and the unit test bundle SHALL use the Kotlin code linked into its host app instead of linking a second copy of the Kotlin runtime, which a unit test SHALL verify by observing from the test bundle the container that app code created. When the JDK is missing, the build phase SHALL fail with a message that points to `shared/README.md`.

#### Scenario: Shared code changes between builds

- **WHEN** a public function in `:bridge` changes and the app is built with `mobilebuildmcp simulator build`
- **THEN** the build log shows the Swift Export task running and Swift code compiles against the changed function

#### Scenario: Nothing in shared changed

- **WHEN** the app is built twice without changes under `shared/`
- **THEN** the Gradle tasks of the second build report up-to-date

#### Scenario: Building without a JDK

- **WHEN** the app is built on a machine where no JDK is found
- **THEN** the build fails in the Swift Export build phase with a message that names `shared/README.md`


<!-- @trace
source: 02-kmp-shared-skeleton
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - README.md
  - apps/ios/BuyLedger.xcodeproj/project.xcproj
  - apps/ios/BuyLedger/App/AppLaunchConfigurator.swift
  - apps/ios/BuyLedger/App/BuyLedgerApp.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - apps/ios/README.md
  - apps/ios/scripts/embed-kotlin-shared.sh
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/CoreModule.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedKoin.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedStartResult.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEnvironment.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/settings.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.shared-module.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftDeclarations.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTasks.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CanonicalDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/IdGenerator.kt
  - shared/gradle.properties
  - shared/gradle/gradle-daemon-jvm.properties
  - shared/gradle/libs.versions.toml
  - shared/gradle/wrapper/gradle-wrapper.jar
  - shared/gradle/wrapper/gradle-wrapper.properties
  - shared/gradlew
  - shared/gradlew.bat
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/androidHostTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleVerifyTest.kt
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleTest.kt
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ModuleLayersTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftDeclarationsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CanonicalDecimalTest.kt
-->

---
### Requirement: Swift reaches the dependency container only through non-generic entry functions

Swift code SHALL initialise the app-wide shared dependency container only by calling the exported `initKoin` entry function, once per process, from the app entry point before any shared object is used. Swift code SHALL obtain shared objects only through exported accessor functions or accessor members of an exported environment object, none of which takes a generic parameter. Tests that need their own shared state SHALL create an isolated environment through an exported entry function that builds a separate container, and SHALL NOT replace or reset the app-wide container. No Koin type, `KoinComponent` conformance or generic `get` call SHALL appear in Swift source. A second call to `initKoin` SHALL NOT terminate the process and SHALL report the misuse through a result value.

#### Scenario: App launch

- **WHEN** the app launches in its normal mode
- **THEN** `initKoin` runs exactly once before the persistence container is created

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


<!-- @trace
source: 02-kmp-shared-skeleton
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - README.md
  - apps/ios/BuyLedger.xcodeproj/project.xcproj
  - apps/ios/BuyLedger/App/AppLaunchConfigurator.swift
  - apps/ios/BuyLedger/App/BuyLedgerApp.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - apps/ios/README.md
  - apps/ios/scripts/embed-kotlin-shared.sh
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/CoreModule.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedKoin.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedStartResult.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEnvironment.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/settings.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.shared-module.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftDeclarations.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTasks.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CanonicalDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/IdGenerator.kt
  - shared/gradle.properties
  - shared/gradle/gradle-daemon-jvm.properties
  - shared/gradle/libs.versions.toml
  - shared/gradle/wrapper/gradle-wrapper.jar
  - shared/gradle/wrapper/gradle-wrapper.properties
  - shared/gradlew
  - shared/gradlew.bat
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/androidHostTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleVerifyTest.kt
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleTest.kt
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ModuleLayersTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftDeclarationsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CanonicalDecimalTest.kt
-->

---
### Requirement: Shared code reads time and identifiers only through injected abstractions

Shared Kotlin production code SHALL read the current time only through an injected `Clock` and SHALL create identifiers only through an injected identifier generator. Direct use of `Clock.System` or random identifier factories SHALL appear only where the production implementations are registered in a dependency module. Tests SHALL inject fixed implementations.

#### Scenario: A shared function needs the current time

- **WHEN** shared production code computes a value that depends on the current time
- **THEN** it obtains the time from an injected `Clock`, and a test can fix that time to a literal instant


<!-- @trace
source: 02-kmp-shared-skeleton
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - README.md
  - apps/ios/BuyLedger.xcodeproj/project.xcproj
  - apps/ios/BuyLedger/App/AppLaunchConfigurator.swift
  - apps/ios/BuyLedger/App/BuyLedgerApp.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - apps/ios/README.md
  - apps/ios/scripts/embed-kotlin-shared.sh
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/CoreModule.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedKoin.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedStartResult.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEnvironment.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/settings.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.shared-module.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftDeclarations.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTasks.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CanonicalDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/IdGenerator.kt
  - shared/gradle.properties
  - shared/gradle/gradle-daemon-jvm.properties
  - shared/gradle/libs.versions.toml
  - shared/gradle/wrapper/gradle-wrapper.jar
  - shared/gradle/wrapper/gradle-wrapper.properties
  - shared/gradlew
  - shared/gradlew.bat
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/androidHostTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleVerifyTest.kt
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleTest.kt
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ModuleLayersTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftDeclarationsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CanonicalDecimalTest.kt
-->

---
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


<!-- @trace
source: 04-kmp-domain-parity
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/CustomerRowsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/FeeEntryEditingParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/InsightsStatsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/OrderMutationParity.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/IosPlatformModule.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/androidMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.android.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/Campaign.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCode.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CustomerTier.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeCalculation.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeEntryOrigin.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemValue.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRateBase.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRounding.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FxRateSnapshot.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendar.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCustomer.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrder.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrderItem.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrdering.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameCollator.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderFeeEntry.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderSourceInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentMethodInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentReceiptStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PhotoRef.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnum.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespace.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DecimalArithmeticParity.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollator.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.ios.kt
  - shared/domain/build.gradle.kts
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/Amounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoClose.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignProfitRank.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CustomerRows.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/DashboardStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversion.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeBaseAmounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsDateRange.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsHeatmap.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LedgerReadOrder.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulas.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryResolver.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderMerging.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/QuotePricing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/RevenueAttribution.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignAutoCloseParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CustomerRowsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DashboardStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryEditingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryResolutionParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/InsightsStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderMutationParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCalendar.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/QuotePricingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RevenueAttributionParity.kt
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/customer-rows.json
  - shared/fixtures/parity/fee-entry-editing.json
  - shared/fixtures/parity/insights-stats.json
  - shared/fixtures/parity/order-mutation.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/androidHostTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.android.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifference.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCampaign.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityFixture.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityOrder.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityPaymentMethodFlags.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySerializers.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/parity-support/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.ios.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/androidHostTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalOracleTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCodeTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendarTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrderingTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/NameKeyTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnumTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifferenceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubjectTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/AppleWhitespaceTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollatorTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoCloseTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignSummaryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CustomerRowsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/DashboardStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversionTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/InsightsStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulasTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderMergingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/QuotePricingTest.kt
  - shared/domain/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorFixtureTest.kt
-->

---
### Requirement: Dependency graphs are verified before they run

Every shared and Android dependency module SHALL be checked with Koin's `verify()` in an Android host test, and every iOS-only module SHALL be exercised by an iOS simulator test that calls `initKoin` and then calls every exported accessor function. A missing binding SHALL fail one of these tests rather than crash the app at run time.

#### Scenario: A binding is removed

- **WHEN** the registration of the `Clock` binding is removed from `coreModule`
- **THEN** the Android host test that calls `verify()` fails

#### Scenario: Calling every accessor on iOS

- **WHEN** the iOS simulator test initialises the container and calls each exported accessor
- **THEN** every call returns an object and the test passes


<!-- @trace
source: 02-kmp-shared-skeleton
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - README.md
  - apps/ios/BuyLedger.xcodeproj/project.xcproj
  - apps/ios/BuyLedger/App/AppLaunchConfigurator.swift
  - apps/ios/BuyLedger/App/BuyLedgerApp.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - apps/ios/README.md
  - apps/ios/scripts/embed-kotlin-shared.sh
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/CoreModule.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedKoin.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedStartResult.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEnvironment.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/settings.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.shared-module.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftDeclarations.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTasks.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CanonicalDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/IdGenerator.kt
  - shared/gradle.properties
  - shared/gradle/gradle-daemon-jvm.properties
  - shared/gradle/libs.versions.toml
  - shared/gradle/wrapper/gradle-wrapper.jar
  - shared/gradle/wrapper/gradle-wrapper.properties
  - shared/gradlew
  - shared/gradlew.bat
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/androidHostTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleVerifyTest.kt
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleTest.kt
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ModuleLayersTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftDeclarationsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CanonicalDecimalTest.kt
-->

---
### Requirement: Only the bridge module is visible to Swift

The iOS app SHALL consume the shared code through the Swift Export output of the `:bridge` module, whose Swift module name is `BuyLedgerShared`. The declarations visible to Swift SHALL be the public API of `:bridge` and the declarations of other shared modules that this API mentions, directly or through another visible declaration. A visible declaration of another module SHALL stay in that module, and Swift code that uses it SHALL import the Swift module generated for it, whose name SHALL be `BuyLedgerShared` followed by the name of the shared module. The `:bridge` module SHALL depend on the other shared modules as implementation dependencies, so that a declaration that its public API does not mention is not exported. `:domain` and every third-party library that `:bridge` declares as a dependency, other than the coroutines library, SHALL be configured as hidden, and no visible declaration SHALL mention a type of a hidden module or of a library that reaches `:bridge` transitively. The boundary rules of `swift-export-interop` SHALL apply to every visible declaration, whichever module declares it. Declarations that exist only for Debug builds, such as the interop probe, SHALL become visible only through Debug-only sources of `:bridge`.

A check in the shared build, which runs without Xcode, SHALL fail when any Swift module generated from a shared module declares `BigDecimal`, `StateFlow`, `SharedFlow`, a Kotlin array or a type that has lost its generic argument, and SHALL fail when the public API causes a Swift module to be generated for a library other than the Kotlin standard library and the coroutines library. A summary that covers every generated Swift module SHALL be committed and SHALL be generated without Debug-only declarations, so that a change of the generated interface, including one caused by a Kotlin upgrade, appears as a diff in review. For the Kotlin standard library and the coroutines library the summary SHALL list only the names of the types, because their members do not depend on this project.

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

#### Scenario: Running the interface check outside Xcode

- **WHEN** `./gradlew check` runs inside `shared/` from a terminal or a continuous integration job without the Xcode build environment
- **THEN** the interface check generates the Swift interface and compares it with the committed summary

#### Scenario: Upgrading Kotlin changes the generated interface

- **WHEN** a pull request raises the pinned Kotlin version, and the declarations generated for a shared module or the types generated for the Kotlin standard library change
- **THEN** the committed interface summary differs from the regenerated one and the check fails until the pull request commits the new summary

<!-- @trace
source: 03-swift-export-interop-spike
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - apps/ios/BuyLedgerTests/Guards/SharedBridgeInterfaceTests.swift
  - apps/ios/BuyLedgerTests/SharedBridge/KotlinReference.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedInteropProbe.swift
  - apps/ios/BuyLedgerTests/SharedBridge/Signal.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SwiftExportCoroutineTests.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SwiftExportLifetimeTests.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SwiftExportPlatformTests.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SwiftExportValueTests.swift
  - apps/ios/CLAUDE.md
  - apps/ios/scripts/embed-kotlin-shared.sh
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/iosDebugMain/kotlin/com/leoho/buyledger/shared/bridge/InteropProbeEntryPoints.kt
  - shared/build-logic/src/main/kotlin/buyledger.shared-module.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftDeclarations.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftRuntimeHeader.kt
  - shared/gradle/libs.versions.toml
  - shared/interop-probe/build.gradle.kts
  - shared/interop-probe/src/iosMain/kotlin/com/leoho/buyledger/shared/interopprobe/CoroutineProbe.kt
  - shared/interop-probe/src/iosMain/kotlin/com/leoho/buyledger/shared/interopprobe/LifetimeProbe.kt
  - shared/interop-probe/src/iosMain/kotlin/com/leoho/buyledger/shared/interopprobe/PlatformProbe.kt
  - shared/interop-probe/src/iosMain/kotlin/com/leoho/buyledger/shared/interopprobe/ProbePlatforms.kt
  - shared/interop-probe/src/iosMain/kotlin/com/leoho/buyledger/shared/interopprobe/ProbeValues.kt
  - shared/interop-probe/src/iosMain/kotlin/com/leoho/buyledger/shared/interopprobe/ValueProbe.kt
  - shared/settings.gradle.kts
tests:
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ModuleLayersTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftRuntimeHeaderTest.kt
-->

---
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


<!-- @trace
source: 04-kmp-domain-parity
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/CustomerRowsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/FeeEntryEditingParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/InsightsStatsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/OrderMutationParity.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/IosPlatformModule.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/androidMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.android.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/Campaign.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCode.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CustomerTier.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeCalculation.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeEntryOrigin.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemValue.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRateBase.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRounding.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FxRateSnapshot.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendar.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCustomer.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrder.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrderItem.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrdering.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameCollator.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderFeeEntry.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderSourceInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentMethodInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentReceiptStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PhotoRef.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnum.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespace.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DecimalArithmeticParity.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollator.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.ios.kt
  - shared/domain/build.gradle.kts
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/Amounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoClose.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignProfitRank.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CustomerRows.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/DashboardStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversion.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeBaseAmounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsDateRange.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsHeatmap.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LedgerReadOrder.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulas.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryResolver.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderMerging.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/QuotePricing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/RevenueAttribution.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignAutoCloseParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CustomerRowsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DashboardStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryEditingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryResolutionParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/InsightsStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderMutationParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCalendar.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/QuotePricingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RevenueAttributionParity.kt
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/customer-rows.json
  - shared/fixtures/parity/fee-entry-editing.json
  - shared/fixtures/parity/insights-stats.json
  - shared/fixtures/parity/order-mutation.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/androidHostTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.android.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifference.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCampaign.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityFixture.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityOrder.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityPaymentMethodFlags.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySerializers.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/parity-support/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.ios.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/androidHostTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalOracleTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCodeTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendarTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrderingTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/NameKeyTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnumTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifferenceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubjectTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/AppleWhitespaceTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollatorTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoCloseTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignSummaryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CustomerRowsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/DashboardStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversionTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/InsightsStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulasTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderMergingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/QuotePricingTest.kt
  - shared/domain/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorFixtureTest.kt
-->

---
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

<!-- @trace
source: 04-kmp-domain-parity
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/CustomerRowsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/FeeEntryEditingParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/InsightsStatsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/OrderMutationParity.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/IosPlatformModule.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/androidMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.android.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/Campaign.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCode.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CustomerTier.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeCalculation.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeEntryOrigin.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemValue.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRateBase.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRounding.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FxRateSnapshot.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendar.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCustomer.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrder.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrderItem.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrdering.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameCollator.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderFeeEntry.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderSourceInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentMethodInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentReceiptStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PhotoRef.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnum.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespace.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DecimalArithmeticParity.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollator.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.ios.kt
  - shared/domain/build.gradle.kts
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/Amounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoClose.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignProfitRank.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CustomerRows.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/DashboardStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversion.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeBaseAmounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsDateRange.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsHeatmap.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LedgerReadOrder.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulas.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryResolver.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderMerging.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/QuotePricing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/RevenueAttribution.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignAutoCloseParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CustomerRowsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DashboardStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryEditingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryResolutionParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/InsightsStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderMutationParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCalendar.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/QuotePricingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RevenueAttributionParity.kt
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/customer-rows.json
  - shared/fixtures/parity/fee-entry-editing.json
  - shared/fixtures/parity/insights-stats.json
  - shared/fixtures/parity/order-mutation.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/androidHostTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.android.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifference.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCampaign.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityFixture.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityOrder.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityPaymentMethodFlags.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySerializers.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/parity-support/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.ios.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/androidHostTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalOracleTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCodeTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendarTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrderingTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/NameKeyTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnumTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifferenceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubjectTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/AppleWhitespaceTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollatorTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoCloseTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignSummaryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CustomerRowsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/DashboardStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversionTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/InsightsStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulasTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderMergingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/QuotePricingTest.kt
  - shared/domain/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorFixtureTest.kt
-->