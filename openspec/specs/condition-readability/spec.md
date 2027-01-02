# condition-readability Specification

## Purpose

TBD - created by archiving change 'condition-readability-refactor'. Update Purpose after archive.

## Requirements

### Requirement: Targeted multi-clause conditions use named rule boundaries

The implementation SHALL express the six targeted multi-clause rules through named, side-effect-free snapshots, predicates, collections, or computed properties. The application and test call sites MUST NOT repeat the original long boolean chains for payment-flag changes, merge eligibility, editor dirty state, delivery status membership, active filter state, or localization forbidden patterns.

#### Scenario: Payment flags are compared as one value

- **GIVEN** a payment-method edit form that holds the two flags read when it was opened (cardless and bank transfer) and the two requested flags
- **WHEN** the edit flow compares the stored flags with the two requested flags
- **THEN** it compares them as one flag value, and the classification counts as changed if and only if at least one flag differs

#### Scenario: Merge eligibility is evaluated by a named predicate

- **GIVEN** a primary order and an input list containing the primary order, merged orders, cancelled orders, different-currency orders, different-customer orders, and valid candidates
- **WHEN** the eligibility rule filters the list
- **THEN** it keeps only valid candidates and does not change their order

#### Scenario: Editor dirty state is evaluated from snapshots

- **GIVEN** a payment-method edit form that holds the original values and the draft values
- **WHEN** the name or either of the two flags differs
- **THEN** the form reports unsaved changes; when all values are equal, it reports none

#### Scenario: Delivery status membership is centralized

- **GIVEN** orders with statuses arrived, delivered, pickedUp, partiallyArrived, cancelled, and merged
- **WHEN** CampaignSummary calculates arrivedCount
- **THEN** only arrived, delivered, and pickedUp contribute to arrivedCount

#### Scenario: Active filter state is named

- **GIVEN** a filter selection with datePeriod all, an empty category set, and no payment method
- **WHEN** the order list or the draft of the filter sheet reports whether a date, category or payment method filter is active
- **THEN** it reports that none of them is active
- **WHEN** datePeriod is not all, the category set is non-empty, or a payment method is set
- **THEN** it reports that at least one of them is active; the search text and the status filter do not count

#### Scenario: Localization forbidden patterns are data-driven

- **GIVEN** source text containing any one of the three existing forbidden navigationTitle patterns
- **WHEN** the localization source guard test checks the source
- **THEN** the check reports a violation
- **WHEN** source text contains none of the patterns
- **THEN** the check reports no violation

#### Scenario: Targeted rules agree with the truth table

- **WHEN** a targeted rule is evaluated with an input listed in the truth table below
- **THEN** it produces the expected result listed for that input

##### Example: Targeted rule truth table

| Rule | Input | Expected result |
| ----- | ----- | --------------- |
| Payment flags | stored=(false,false), requested=(false,true) | classification changed |
| Merge eligibility | candidate.status=cancelled | candidate excluded |
| Editor dirty state | draft name differs from initial name | unsaved changes reported |
| Delivery membership | status=partiallyArrived | does not increment arrivedCount |
| Active filter | date period all, no category, no payment method | no date, category or payment method filter reported as active |
| Localization pattern | source contains .navigationTitle(" | violation=true |




---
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
| Default filter selection | No date, category or payment method filter is reported as active |
| Any forbidden navigationTitle pattern | Localization test reports a violation |
