## MODIFIED Requirements

### Requirement: Long-lived shared work ends through an explicit call

A shared object that keeps running work after a call returns, such as a store or a subscription, SHALL expose an explicit `close` or `cancel` function. For an object that an element of a coordinator holds, Swift SHALL call it when that element is removed from the coordinator, when the launch gate leaves ready, and when the coordinator of the window is released because the window was closed. A close call from the deinitialiser of the type that holds a single object SHALL be only a fallback. Correctness SHALL NOT depend on Swift task cancellation propagating into Kotlin coroutines.

#### Scenario: An element with a shared store is removed

- **WHEN** the element that holds a shared store is removed from its coordinator
- **THEN** the coordinator calls the store's `close` function because of that update, and the store's coroutine scope is cancelled even if Swift task cancellation did not reach Kotlin

#### Scenario: A window is closed

- **WHEN** a window is closed and its app coordinator is released
- **THEN** every shared store that the coordinators of that window still hold is closed exactly once
