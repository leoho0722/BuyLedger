## MODIFIED Requirements

### Requirement: Kotlin exceptions do not cross into Swift

Every shared Kotlin function, property or stream that Swift code can call SHALL catch the exceptions its implementation can raise and SHALL report failures through a sealed result type, except for coroutine cancellation, which SHALL propagate as cancellation. A ledger write is not cancellable: once it was requested, it SHALL run to its end and SHALL return its result also when the awaiting Swift task was cancelled, so Swift SHALL await it in a task of its own and SHALL remove staged files only after it returned. A function that can fail for only one reason MAY return `null` for that failure instead. A cancellable `suspend` function that Swift calls SHALL NOT return an object that the caller has to release, because Swift can receive only the cancellation when it cancels while Kotlin returns the value. This rule SHALL hold regardless of how the Swift Export version in use maps uncaught exceptions.

#### Scenario: A shared operation fails

- **WHEN** a Swift-callable shared operation encounters a database or parsing error
- **THEN** Swift receives a failure case of the operation's result type and the process keeps running

#### Scenario: A shared suspending call is cancelled

- **WHEN** the Swift task awaiting a shared read is cancelled
- **THEN** the call ends with cancellation rather than a failure result

#### Scenario: A ledger write is cancelled

- **GIVEN** a caller that creates an order while another ledger write is still running
- **WHEN** the caller is cancelled before its own write has started
- **THEN** the order is stored once and the caller receives the success of the write
