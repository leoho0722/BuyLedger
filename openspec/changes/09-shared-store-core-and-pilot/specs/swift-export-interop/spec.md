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

- **GIVEN** a Swift caller that saves an order with one staged photo
- **WHEN** the caller is cancelled before the save returns
- **THEN** the order is stored with its photo, the caller receives the success of the save, and the staged file is removed afterwards

### Requirement: Every Swift-visible bridge function has a Swift test

Every top-level function that the `BuyLedgerShared` module exports to Swift, and every method that its types declare, SHALL be called by at least one test in the app's shared-bridge test directory, because a declaration that mentions a hidden type compiles and terminates the process only when it is called. A method of an exported interface that Swift implements is called by the shared module instead, so it SHALL count as tested when a Swift type in that test directory implements the interface and the tests drive it through the shared module. A check SHALL compare the functions and methods listed in the committed Swift interface summary, except the ones that the generator adds to data classes and sealed types, with the test sources and SHALL fail for one that no test calls.

#### Scenario: Adding an entry function without a test

- **WHEN** the interface summary lists a new entry function that no shared-bridge test calls
- **THEN** the check fails and names the function

#### Scenario: Adding a method to a bridge type without a test

- **WHEN** the interface summary lists a new method of a bridge type that no shared-bridge test calls
- **THEN** the check fails and names the method

#### Scenario: A Swift type implements an exported interface

- **GIVEN** the interface summary lists an exported interface with two methods and a class with one method
- **WHEN** a Swift type in the shared-bridge test directory implements the two methods and no test calls the method of the class
- **THEN** the check reports only the method of the class
