## MODIFIED Requirements

### Requirement: Refactoring preserves existing behavior

The refactor SHALL preserve the existing public interfaces, screen intents, view behavior, persistence behavior, error behavior, serialized data, and localization test coverage.

#### Scenario: Existing feature flows remain unchanged

- **WHEN** the payment-method edit, order-merge, campaign-summary, or order-filter flow runs with existing inputs
- **THEN** it produces the same state transitions, candidate ordering, counts, ratios, filter selection state, and confirmation behavior as before the refactor

##### Example: Existing flow outputs

- **GIVEN** a valid merge candidate list [O2, O3] and a primary order O1
- **WHEN** the eligibility rule evaluates the list
- **THEN** the returned order identifiers remain [O2, O3] in the same order

#### Scenario: Existing invalid and boundary inputs remain unchanged

- **WHEN** a stored payment flag is absent, a merge candidate fails any eligibility rule, no orders are active, a filter is at its default, or a source contains a forbidden localization pattern
- **THEN** the result matches the existing behavior and no new error or fallback path is introduced

##### Example: Boundary outputs

| Boundary input | Expected output |
| -------------- | --------------- |
| Missing stored payment flag | Treat the missing flag as false |
| All orders cancelled or merged | Preserve the existing zero active-count and ratio behavior |
| Default filter selection | isActive=false |
| Any forbidden navigationTitle pattern | Localization test reports a violation |
