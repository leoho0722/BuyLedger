## MODIFIED Requirements

### Requirement: Swift-facing streams are declared as Flow with a current-value accessor

A shared API that delivers a sequence of values to Swift SHALL declare its return type as `Flow`, not `StateFlow` or `SharedFlow`. When the stream represents state that always has a current value, the same API surface SHALL also expose a non-suspending function that returns the current value, so Swift can render the first frame before the first element arrives.

#### Scenario: Exposing the state of a screen to Swift

- **WHEN** a shared object exposes a state stream to Swift
- **THEN** Swift sees a function returning `Flow` of the state and a separate function returning the current state

### Requirement: Kotlin objects cross Swift concurrency domains only through declared wrappers

Exported Kotlin classes, data classes and enums are not `Sendable`. Swift code SHALL capture a long-lived Kotlin object, such as a repository, in a `@Sendable` closure or pass it between actors only through a wrapper type that the app declares for that purpose. The wrapper SHALL hold only objects that are designed for use from any thread and SHALL expose the object through a computed property. A facade that serves one screen SHALL be held by a `@MainActor` type, SHALL NOT be wrapped, and SHALL therefore offer Swift only synchronous functions and flows, because Swift rejects a call to a `suspend` member of an object that an actor-isolated property holds. Data values that cross an isolation boundary SHALL first be converted to app types. App types other than the declared wrapper SHALL NOT be marked `@unchecked Sendable` to hold Kotlin objects, and exported Kotlin types SHALL NOT be extended with an unchecked `Sendable` conformance.

#### Scenario: A Swift service captures a shared repository

- **WHEN** a `Sendable` Swift service captures a shared repository in its `@Sendable` closures
- **THEN** it captures the repository through the declared wrapper type, and the code compiles under Swift 6 strict concurrency checking
