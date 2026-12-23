## MODIFIED Requirements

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
