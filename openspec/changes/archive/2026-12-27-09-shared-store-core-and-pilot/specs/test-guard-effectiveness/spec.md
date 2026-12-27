## ADDED Requirements

### Requirement: A behaviour moved to a shared store keeps an equivalent test

When a TCA feature or another Swift component is replaced by shared code, every behaviour that its removed tests assert SHALL be asserted by at least one of these before the removed tests are deleted: a test of the shared code, a parity fixture case for a calculation that is compared value by value, or a platform test. A platform test SHALL be used only for behaviour that stays on the platform: focus, text selection, the unparsed text of a numeric field, the mapping of the state into Swift values, formatting and navigation. A removed test that asserts several kinds of behaviour SHALL be mapped to a test for each. The change SHALL list the mapping from each removed test to its replacement, SHALL state the reason for each platform test, and SHALL list a removed test whose behaviour no longer exists together with the reason. A replacement SHALL pass before the removed test is deleted.

#### Scenario: Removing the customers feature tests

- **WHEN** the TCA tests of the customers feature are deleted
- **THEN** the change lists for each deleted test the shared store test, the parity fixture case or the platform test that asserts the same behaviour

#### Scenario: Removing a test that opens a picker and dismisses the keyboard

- **WHEN** a TCA test that asserts both the presented picker and the cleared focus is deleted
- **THEN** the change maps the presented picker to a shared store test and the cleared focus to a platform test

#### Scenario: Removing the tests of the mirrored services

- **WHEN** the Swift tests of the services that repeated writes on the shared database are deleted
- **THEN** the change lists for each deleted test a ledger writer test, a write-back test, or the reason why the behaviour no longer exists

## MODIFIED Requirements

### Requirement: Feature reducer tests run through TestStore

A unit test that drives a TCA feature reducer SHALL drive it through `TestStore`, so that every state change and every received action is checked. A test of a binding SHALL send the binding action that the view actually sends: a top-level field or a writable computed property sends its own key path, and a nested field sends the whole enclosing value. Creating a `Store` SHALL be limited to snapshot tests, whose views accept only a `Store`, and to the tests that verify in a running store that removing an element closes its shared store once and delivers its outputs; the scan SHALL list the files of the latter by name with the reason. A source scan SHALL fail when a `Store` is created outside the snapshot test directory and the listed files in a form the scan recognises (`Store(`, `Store<…>(`, `StoreOf<…>(`), SHALL report the original file and line of each finding, and SHALL fail when it reads no source files; other construction forms are reviewed by hand.

#### Scenario: A nested binding sends the whole draft

- **GIVEN** the order editor test that changes the customer name
- **WHEN** the test drives the binding the editor view uses for the customer name
- **THEN** it sends the binding action for the whole draft with the changed name, and asserts the resulting state

#### Scenario: A Store outside snapshot tests is rejected by the scan

- **WHEN** a unit test outside the snapshot test directory contains `_ = Store(initialState: SettingsFeature.State()) { SettingsFeature() }`
- **THEN** the source scan fails and names that file and the line of the statement as it appears in the source file

#### Scenario: Snapshot tests keep their Store

- **WHEN** a snapshot test creates a `Store` for the view it renders
- **THEN** the source scan does not report it

#### Scenario: An empty scan does not pass

- **WHEN** the unit test directory resolves to no readable source files
- **THEN** the scan fails instead of passing with zero findings

#### Scenario: The listed lifetime tests keep their Store

- **GIVEN** the scan lists the file that tests how shared stores are closed
- **WHEN** a test in that file creates a `Store` and a test in an unlisted file next to it creates one as well
- **THEN** the source scan reports only the unlisted file
