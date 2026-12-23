# swift-export-interop Specification

## Purpose

規定 Swift 與共用 Kotlin 程式碼之間經 Swift Export 交換資料與控制流程的邊界規則：Kotlin 例外不跨界、Swift 實作的非同步成員用 `suspend`、Kotlin 處理平台呼叫的取消與較晚到的結果、串流只用 `Flow` 且 Swift 往 Kotlin 經 Kotlin 提供的推送型別、一次性輸出保留到 Swift 取走、不用泛型與 Kotlin 陣列、金額以字串傳遞、二進位內容以檔案路徑傳遞、Kotlin 物件跨併發邊界的包裝、短名稱不與 App 型別相撞、物件用完後釋放、生命週期明確結束、回主執行緒更新畫面，以及這些規則所依據的互通實測要記錄並在 Kotlin 升級時重跑。規則適用於 Swift 看得到的每一個共用宣告，不論它宣告在哪個模組。不涵蓋哪些宣告對 Swift 公開，以及共用模組的建置與 Koin 入口 (見 `kmp-shared-module`)。

## Requirements

### Requirement: Kotlin exceptions do not cross into Swift

Every shared Kotlin function, property or stream that Swift code can call SHALL catch the exceptions its implementation can raise and SHALL report failures through a sealed result type, except for coroutine cancellation, which SHALL propagate as cancellation. A function that can fail for only one reason MAY return `null` for that failure instead. A cancellable `suspend` function that Swift calls SHALL NOT return an object that the caller has to release, because Swift can receive only the cancellation when it cancels while Kotlin returns the value. This rule SHALL hold regardless of how the Swift Export version in use maps uncaught exceptions.

#### Scenario: A shared operation fails

- **WHEN** a Swift-callable shared operation encounters a database or parsing error
- **THEN** Swift receives a failure case of the operation's result type and the process keeps running

#### Scenario: A shared suspending call is cancelled

- **WHEN** the Swift task awaiting a shared suspending call is cancelled
- **THEN** the call ends with cancellation rather than a failure result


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
### Requirement: Swift implementations of shared interfaces report failures as values

A Swift type that implements a shared Kotlin interface SHALL catch the Swift errors its implementation can raise and SHALL return the interface's failure result instead of throwing. It MAY throw a cancellation error only when its own task was cancelled, and after a cancellation it SHALL return promptly, because Kotlin waits for the implementation to end before it continues. A member whose Swift implementation completes without waiting, such as reading a built-in credential, SHALL be synchronous. Kotlin MAY call a synchronous member from any thread, including the main thread from which Swift called Kotlin, so its Swift implementation SHALL NOT wait and SHALL NOT switch to an actor; when the implementation performs blocking input or output, Kotlin SHALL call it on a background dispatcher. A member whose Swift implementation is asynchronous, such as a network request, a calendar operation or a write into the Swift persistence actor, SHALL be declared as a Kotlin `suspend` member that Swift implements with an `async` method. An interface SHALL NOT hand Swift a completion callback or ask Swift for a cancellable job object to express a single asynchronous result.

#### Scenario: The Swift implementation hits an error

- **WHEN** the Swift implementation of a shared interface fails to read its platform data
- **THEN** Kotlin receives the interface's failure result value

#### Scenario: Designing a new Swift-implemented interface

- **WHEN** a change adds an interface that Swift implements
- **THEN** its asynchronous members are `suspend` members and its other members are synchronous

#### Scenario: An asynchronous Swift implementation is cancelled

- **GIVEN** Kotlin is waiting for a `suspend` member that Swift implements
- **WHEN** Kotlin cancels the waiting coroutine
- **THEN** the Swift task that runs the implementation is cancelled, and Kotlin continues after the implementation has ended

#### Scenario: Kotlin calls a synchronous member from the main thread

- **GIVEN** Swift calls a non-suspending Kotlin function on the main thread
- **WHEN** that function calls a synchronous member of a Swift implementation
- **THEN** the member runs on the main thread, and its result returns to Swift without a deadlock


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
### Requirement: Kotlin code that calls platform members handles late results and cancellation

Kotlin SHALL call the `suspend` members of a Swift-implemented interface through one shared helper that turns an exception into the caller's failure result, that rethrows a cancellation when the calling coroutine itself is cancelled, and that treats a cancellation exception as a failure when the calling coroutine is still active. A value that a Swift implementation returns after the call was cancelled still reaches Kotlin, so Kotlin code that writes such a value into persistent or shared state SHALL first verify that its coroutine is still active. A call whose result has to be recorded even when the caller is cancelled, such as the creation of a calendar event whose identifier has to be stored, SHALL run together with the recording in a non-cancellable scope.

#### Scenario: A Swift implementation ignores the cancellation

- **GIVEN** Kotlin has cancelled a call to a `suspend` member, and the Swift implementation completes its work instead of ending early
- **WHEN** the implementation returns a value
- **THEN** Kotlin has waited for the implementation and receives the value, and code that checks its coroutine before writing does not write it

#### Scenario: A Swift implementation throws a cancellation error by itself

- **GIVEN** neither the Kotlin coroutine nor the Swift task is cancelled
- **WHEN** a Swift implementation throws a cancellation error
- **THEN** the helper reports a failure result, and the calling coroutine continues

#### Scenario: A call whose result has to be recorded is cancelled

- **GIVEN** Kotlin calls a `suspend` member in a non-cancellable scope
- **WHEN** the surrounding coroutine is cancelled before the Swift implementation has finished
- **THEN** the Swift task is not cancelled, and Kotlin receives the value that the implementation returns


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
### Requirement: Swift-facing streams are declared as Flow with a current-value accessor

A shared API that delivers a sequence of values to Swift SHALL declare its return type as `Flow`, not `StateFlow` or `SharedFlow`. When the stream represents state that always has a current value, the same API surface SHALL also expose a non-suspending function that returns the current value, so Swift can render the first frame before the first element arrives.

#### Scenario: Exposing a feature state to Swift

- **WHEN** a shared object exposes a state stream to Swift
- **THEN** Swift sees a function returning `Flow` of the state and a separate function returning the current state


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
### Requirement: Swift-facing APIs carry no generic type parameters

Shared classes, functions and interfaces visible to Swift SHALL NOT declare generic type parameters. Generic shared types SHALL be wrapped by concrete, non-generic facade types before they are exposed. Collections returned to Swift SHALL be plain `List` values of concrete element types. A Swift-visible function SHALL NOT rely on a default argument value, because Swift callers have to pass every argument.

#### Scenario: Exposing a generic store

- **WHEN** a generic `Store<State, Action, Dependencies>` needs to be used from Swift
- **THEN** Swift receives a concrete facade class for that feature, and no exported declaration names the generic type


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
### Requirement: Monetary values cross the boundary as canonical decimal strings

Amounts, rates and ratios SHALL cross between Kotlin and Swift as canonical decimal strings, and Kotlin `BigDecimal` SHALL NOT appear in any Swift-visible declaration. Swift SHALL convert such a string to `Decimal` with the canonical parser and SHALL treat a string it cannot parse as a failure rather than as zero.

#### Scenario: Reading an order amount in Swift

- **WHEN** Swift receives an order whose charged amount is `1234.5`
- **THEN** the shared type carries the string `"1234.5"`, and the Swift adapter produces the `Decimal` value 1234.5

#### Scenario: An unparsable amount

- **WHEN** the Swift adapter receives the amount string `"1,5"`
- **THEN** it reports a decoding failure and does not substitute zero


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
### Requirement: One-time outputs stay in Kotlin until Swift takes them

A shared object that produces outputs which Swift has to handle exactly once, such as a request to close a screen, SHALL keep each output until Swift takes it with a synchronous call, and SHALL NOT deliver such outputs only through a stream, because an element that is sent while Swift cancels the iteration can be lost. A stream MAY signal that outputs are waiting; such a stream SHALL represent a state with a current value, so that a new collector learns about outputs that were produced before it started.

#### Scenario: A screen stops listening while an output is produced

- **GIVEN** Swift observes a shared object that produces one-time outputs
- **WHEN** Swift stops observing at the moment an output is produced and starts observing again later
- **THEN** the next take call returns that output, and later take calls do not return it again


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
### Requirement: Objects that cross the boundary are released after their last use

A Kotlin object that was passed to Swift SHALL become collectable once neither language references it, and a Swift object that was passed to Kotlin SHALL be deinitialised after Kotlin has stopped referencing it and has collected garbage. When the pinned Kotlin version does not satisfy this by itself, the shared build SHALL correct every Swift package that it generates, the iOS build SHALL fail when the header that the app compiles against lacks the correction, and the shared build SHALL fail once the correction is no longer needed. A Swift loop that reads many Kotlin objects without suspending SHALL drain an autorelease pool for each batch. Because the time of a Kotlin garbage collection is not defined, code SHALL NOT rely on the time at which a Swift implementation of a shared interface is deinitialised.

#### Scenario: Swift reads a state repeatedly

- **WHEN** Swift reads each of ten successive values of a shared state and keeps none of them
- **THEN** after a garbage collection only the current value still exists in Kotlin

#### Scenario: Swift keeps a Kotlin object

- **WHEN** Kotlin no longer references an object that Swift still holds, and a garbage collection runs
- **THEN** the object still exists, and it is collected after Swift releases it

#### Scenario: Kotlin has finished with a Swift implementation

- **GIVEN** Kotlin has called a synchronous and a `suspend` member of a Swift implementation
- **WHEN** neither language references the implementation any more and a garbage collection runs
- **THEN** the Swift implementation is deinitialised

#### Scenario: The Kotlin version already contains the correction

- **WHEN** the pinned Kotlin version generates a Swift package that needs no correction
- **THEN** the shared build fails and states that the correction has to be removed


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
### Requirement: Long-lived shared work ends through an explicit call

A shared object that keeps running work after a call returns, such as a store, a subscription or an import, SHALL expose an explicit `close` or `cancel` function, and Swift SHALL call it when the owning object is released. Correctness SHALL NOT depend on Swift task cancellation propagating into Kotlin coroutines.

#### Scenario: A screen owning a shared store disappears

- **WHEN** the Swift model that owns a shared store is deinitialised
- **THEN** it calls the store's `close` function, and the store's coroutine scope is cancelled even if Swift task cancellation did not reach Kotlin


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
### Requirement: Values from shared calls update UI state on the main actor

Swift code SHALL apply values received from a shared suspending call or a shared stream to UI-observed state only on the main actor, because an awaited shared call returns to the actor of the calling Swift code and does not move that code to the main actor.

#### Scenario: A stream element arrives

- **WHEN** a Swift model receives the next element of a shared state stream
- **THEN** it assigns the element to its observed property from a `@MainActor` context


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
### Requirement: Interop findings are recorded and re-verified on Kotlin upgrades

The behaviours these rules depend on SHALL be recorded in `shared/README.md` with the result, the evidence (a test name or the steps of a manual experiment), the Kotlin version and the date. The interop probe tests SHALL run in Debug builds only, and the interop probe module SHALL NOT be linked into Release builds. A pull request that changes the pinned Kotlin version SHALL run the interop probe tests and update the recorded findings when a result changes.

#### Scenario: Upgrading the Kotlin patch version

- **WHEN** a pull request changes the pinned Kotlin version
- **THEN** the interop probe tests run and pass, or the findings table and any affected rule are updated in the same pull request

#### Scenario: Archiving a Release build

- **WHEN** the app is built with the Release configuration
- **THEN** the build output contains no Swift module exported from the interop probe module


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
### Requirement: Binary content crosses the boundary as file paths

Photos and any other binary content SHALL cross between Swift and Kotlin as paths to files, not as byte values: the sending side SHALL write the bytes to a file under a directory that both sides are configured with and SHALL pass its path, and the receiving side SHALL read the file as a stream. Kotlin arrays SHALL NOT appear in any Swift-visible declaration, because every element crosses the language boundary separately and because creating one in Swift terminates the process. `List<Byte>`, `NSData` and encoded byte strings SHALL NOT carry binary content. Shared state exposed to Swift SHALL refer to binary content by a reference, such as a content hash and a byte count, and SHALL NOT hold the bytes.

#### Scenario: Swift hands a new photo to Kotlin

- **WHEN** Swift passes a normalised photo of 500 KB to a shared operation
- **THEN** Swift writes it to a temporary file in the configured photo directory and passes the path, and the shared operation reads the file instead of receiving the bytes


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
### Requirement: Swift pushes stream values into Kotlin through a Kotlin-provided type

When a shared interface that Swift implements delivers a sequence of values to Kotlin, the interface SHALL declare a `suspend` member that receives an object of a Kotlin-provided push type with a function that emits one value. The Swift implementation SHALL emit through that object, MAY emit from any thread until the member returns, SHALL NOT emit after that, and SHALL return when no further value will follow, and Kotlin SHALL expose the values to other Kotlin code as a `Flow`. Swift SHALL NOT be required to construct or return a Kotlin `Flow`.

#### Scenario: Swift reports changed settings

- **WHEN** the Swift implementation of a settings interface observes changes and emits a value for each through the push object
- **THEN** Kotlin collectors of the settings `Flow` receive every value in the order in which Swift emitted them

#### Scenario: Kotlin stops collecting

- **GIVEN** Kotlin collects the `Flow` that a Swift implementation feeds
- **WHEN** the collection is cancelled
- **THEN** the Swift task that runs the implementation is cancelled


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
### Requirement: Kotlin objects cross Swift concurrency domains only through declared wrappers

Exported Kotlin classes, data classes and enums are not `Sendable`. Swift code SHALL capture a long-lived Kotlin object, such as a repository, in a `@Sendable` closure or pass it between actors only through a wrapper type that the app declares for that purpose. The wrapper SHALL hold only objects that are designed for use from any thread and SHALL expose the object through a computed property. A facade that serves one screen SHALL be held by a `@MainActor` type, SHALL NOT be wrapped, and SHALL therefore offer Swift only synchronous functions and flows, because Swift rejects a call to a `suspend` member of an object that an actor-isolated property holds. Data values that cross an isolation boundary SHALL first be converted to app types. App types other than the declared wrapper SHALL NOT be marked `@unchecked Sendable` to hold Kotlin objects, and exported Kotlin types SHALL NOT be extended with an unchecked `Sendable` conformance.

#### Scenario: A dependency client captures a shared repository

- **WHEN** a `Sendable` dependency client captures a shared repository in its `@Sendable` closures
- **THEN** it captures the repository through the declared wrapper type, and the code compiles under Swift 6 strict concurrency checking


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
### Requirement: Short Swift names do not collide with app type names

A type that Swift can name without a namespace, which is every type that a generated Swift module declares at its top level, SHALL NOT have the same name as a type declared in the iOS app module, because the compiler rejects the unqualified name in a file that sees both. Only the bridge module SHALL configure a root package, because that setting creates the top-level names. A type that Swift can name only through its full Kotlin package MAY reuse an app type name, and the app SHALL refer to such types through one namespace alias per shared module, whose name is `Shared` followed by the module name. A check SHALL compare the top-level names that the committed Swift interface summary lists for every generated `BuyLedgerShared` module with the type names declared in the app sources and SHALL fail on a match.

#### Scenario: A bridge type reuses an app type name

- **WHEN** the bridge module declares a type named `LedgerOrder` while the app module also declares `LedgerOrder`
- **THEN** the name check fails and names the type

#### Scenario: A type of another shared module reuses an app type name

- **GIVEN** `:core-model` and the app module both declare `OrderStatus`
- **WHEN** a function of `:bridge` mentions the `:core-model` type
- **THEN** the name check passes, and Swift refers to the shared type through the namespace alias of `:core-model`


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
### Requirement: Every Swift-visible bridge function has a Swift test

Every top-level function that the `BuyLedgerShared` module exports to Swift, and every method that its types declare, SHALL be called by at least one test in the app's shared-bridge test directory, because a declaration that mentions a hidden type compiles and terminates the process only when it is called. A check SHALL compare the functions and methods listed in the committed Swift interface summary, except the ones that the generator adds to data classes and sealed types, with the test sources and SHALL fail for one that no test calls.

#### Scenario: Adding an entry function without a test

- **WHEN** the interface summary lists a new entry function that no shared-bridge test calls
- **THEN** the check fails and names the function

#### Scenario: Adding a method to a bridge type without a test

- **WHEN** the interface summary lists a new method of a bridge type that no shared-bridge test calls
- **THEN** the check fails and names the method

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