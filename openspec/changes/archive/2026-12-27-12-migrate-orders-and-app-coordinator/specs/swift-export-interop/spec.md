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

### Requirement: Long-lived shared work ends through an explicit call

A shared object that keeps running work after a call returns, such as a store, a subscription or an import, SHALL expose an explicit `close` or `cancel` function. For an object that an element of a coordinator holds, Swift SHALL call it when that element is removed from the coordinator, when the launch gate leaves ready, and when the coordinator of the window is released because the window was closed. A close call from the deinitialiser of the type that holds a single object SHALL be only a fallback. Correctness SHALL NOT depend on Swift task cancellation propagating into Kotlin coroutines.

#### Scenario: An element with a shared store is removed

- **WHEN** the element that holds a shared store is removed from its coordinator
- **THEN** the coordinator calls the store's `close` function because of that update, and the store's coroutine scope is cancelled even if Swift task cancellation did not reach Kotlin

#### Scenario: A window is closed

- **WHEN** a window is closed and its app coordinator is released
- **THEN** every shared store that the coordinators of that window still hold is closed exactly once




---

### Requirement: Swift-facing APIs carry no generic type parameters

Shared classes, functions and interfaces visible to Swift SHALL NOT declare generic type parameters. Generic shared types SHALL be wrapped by concrete, non-generic facade types before they are exposed. Collections returned to Swift SHALL be plain `List` values of concrete element types. A Swift-visible function SHALL NOT rely on a default argument value, because Swift callers have to pass every argument.

#### Scenario: Exposing a generic store

- **WHEN** the generic `Store` with its state, intent and output types needs to be used from Swift
- **THEN** Swift receives a concrete facade class for that feature, and no exported declaration names the generic type




---

### Requirement: Values from shared calls update UI state on the main actor

Swift code SHALL apply values received from a shared suspending call or a shared stream to UI-observed state only on the main actor, because an awaited shared call returns to the actor of the calling Swift code and does not move that code to the main actor.

#### Scenario: A stream element arrives

- **WHEN** the host of a shared store receives the next element of the state stream
- **THEN** it reads the current state again from a `@MainActor` context and updates its observed value there when the mapped value has changed




---
