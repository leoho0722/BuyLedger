## MODIFIED Requirements

### Requirement: Page object contract

A screen exercised by more than one UI test type, or by a multi-step flow, SHALL be represented by a page object conforming to a shared contract. The contract SHALL require a root identifier used to decide readiness and SHALL provide readiness waiting and diagnostics. A screen reachable from root navigation SHALL expose an entry point on its page object that navigates to it and returns the page object only after the destination is in the foreground, showing its content, its loading state, its empty state, its load failure, or a destination already pushed onto it; a test that needs the content then waits for the screen's root identifier and for that content. A screen that another screen presents or pushes SHALL be returned by the presenting page object's action, and that action SHALL return only after the new screen is ready. Both SHALL fail with diagnostics when the screen does not become ready. A test SHALL NOT reimplement navigation that a page object entry point or presenting action provides; a private helper of a single test type that only chains page object calls to set up its Given step is permitted. A test whose subject is not root navigation itself SHALL enter a root destination only through that destination's entry point. A page object SHALL NOT host helpers that other page objects or unrelated screens depend on; such helpers SHALL live in the support layer. Page objects SHALL expose semantic operations and assertions; a test SHALL query app elements directly by identifier only on a screen that has no page object. Checking whether a system container (alert, keyboard, window, tab bar, status bar, navigation bar) is present and reading its frame are not element queries of a screen; passing an identifier or identifier prefix to a shared support assertion is not a direct query either.

#### Scenario: Screen readiness is uniform

- **WHEN** a test navigates to any screen represented by a page object
- **THEN** readiness is decided by that screen's root identifier through the shared contract

#### Scenario: Tests read as flows

- **WHEN** a test exercises a multi-step flow
- **THEN** each step is a semantic call on a page object or a shared support function, and no element query of a screen that has a page object appears in the test file

#### Scenario: Entering a root destination has one shape

- **GIVEN** two test types in different folders that both start from the orders list
- **WHEN** each test opens the orders list
- **THEN** both call the orders page object's entry point, which switches to the orders tab, waits until the orders destination is in the foreground with its list, its loading state, its empty state or its load failure, and returns the orders page object

#### Scenario: A presented screen is returned when ready

- **GIVEN** the orders list page object
- **WHEN** a test taps the add-order action on it
- **THEN** the action returns the order editor page object after the editor's root identifier is ready, or fails with diagnostics

#### Scenario: A Given step chains page object calls in a private helper

- **GIVEN** a test type whose tests all start from a saved order that has no card
- **WHEN** the test type sets up that order
- **THEN** a private helper of that type calls the page object entry point and its actions in sequence, and does not reimplement the tab switch or the readiness wait that the entry point provides




---
