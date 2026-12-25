## REMOVED Requirements

### Requirement: Feature reducer tests run through TestStore

**Reason**: The iOS app no longer contains TCA reducers after Phase 4; every screen is driven by a shared store.
**Migration**: Shared store behaviour is tested with the exhaustive store tester required by `shared-presentation-store` ("Shared stores are tested with exhaustive state assertions"), each removed TCA test is mapped to its replacement as required by "A behaviour moved to a shared store keeps an equivalent test", and navigation behaviour follows "A behaviour moved to a coordinator keeps an equivalent test".

### Requirement: Exhaustive state checking is the default and exceptions are justified in place

**Reason**: The relaxation that this requirement limits (`exhaustivity = .off`) belongs to the TCA test store, which leaves the project together with TCA. The store tester offers no relaxation, so there is no count to bound.
**Migration**: Use the store tester as required by `shared-presentation-store` ("Shared stores are tested with exhaustive state assertions"), which fails on every state change and output that a test does not state.

## ADDED Requirements

### Requirement: A behaviour moved to a coordinator keeps an equivalent test

When a navigation or presentation behaviour moves to a coordinator, every existing test of that behaviour SHALL be mapped to a coordinator test or a shared store test before the existing test is deleted. The coordinator tests SHALL cover that one destination has one arrival path, that switching tabs keeps the stack of each tab, the order of the presentation queue, and actions that switch the tab and present a screen in the same update.

#### Scenario: Deleting the root navigation tests

- **WHEN** the root feature and its tests are deleted
- **THEN** the mapping lists a coordinator test for each deleted test, and the coordinator tests pass

#### Scenario: Adding an order from the dashboard

- **WHEN** the app coordinator handles the new order output of the dashboard store
- **THEN** in one update it selects the orders tab and presents the order edit form

## MODIFIED Requirements

### Requirement: A service a test does not override fails the test that calls it

When a unit test exercises code that calls an operation of a test double the test did not set, the test SHALL fail at that call rather than receiving an empty or default value. A test SHALL set only the operations it expects to be called, and setting one operation of a double SHALL leave its other operations failing when called.

#### Scenario: A missing override fails the test

- **GIVEN** code that calls `OrderService.fetchOrders`
- **WHEN** a test runs that code without setting `fetchOrders`
- **THEN** the test fails and the failure names `OrderService.fetchOrders`

#### Scenario: Setting one operation keeps the others strict

- **GIVEN** a test that sets only `OrderService.saveOrder`
- **WHEN** the code under test also calls `OrderService.removeOrder`
- **THEN** the test fails and the failure names `OrderService.removeOrder`

### Requirement: The unit test host does not run the app launch flow

When the app process runs as the host of unit tests, it SHALL NOT create the app coordinator or a shared store, resolve the production persistence bootstrap, read stored settings, or configure telemetry, so that no service is called outside a running test and the production store is not opened by the host. When the app is launched normally or by UI tests, the launch flow SHALL run unchanged.

#### Scenario: The unit test host shows an empty scene

- **WHEN** the app launches as the host of the unit test bundle
- **THEN** no app coordinator and no shared store are created, and no service operation is called during launch

#### Scenario: UI test launches keep the normal flow

- **WHEN** the app is launched by a UI test with the UI test launch argument
- **THEN** the root interface appears with the injected test dependencies as before

### Requirement: A behaviour moved to a shared store keeps an equivalent test

When a Swift component is replaced by shared code, every behaviour that its removed tests assert SHALL be asserted by at least one of these before the removed tests are deleted: a test of the shared code, a parity fixture case for a calculation that is compared value by value, or a platform test. A platform test SHALL be used only for behaviour that stays on the platform: focus, text selection, the unparsed text of a numeric field, the mapping of the state into Swift values, formatting and navigation. A removed test that asserts several kinds of behaviour SHALL be mapped to a test for each. The change SHALL list the mapping from each removed test to its replacement, SHALL state the reason for each platform test, and SHALL list a removed test whose behaviour no longer exists together with the reason. A replacement SHALL pass before the removed test is deleted.

#### Scenario: Removing the customers feature tests

- **WHEN** the Swift tests of the customers feature are deleted
- **THEN** the change lists for each deleted test the shared store test, the parity fixture case or the platform test that asserts the same behaviour

#### Scenario: Removing a test that opens a picker and dismisses the keyboard

- **WHEN** a Swift test that asserts both the presented picker and the cleared focus is deleted
- **THEN** the change maps the presented picker to a shared store test and the cleared focus to a platform test

#### Scenario: Removing the tests of the mirrored services

- **WHEN** the Swift tests of the services that repeated writes on the shared database are deleted
- **THEN** the change lists for each deleted test a ledger writer test, a write-back test, or the reason why the behaviour no longer exists
