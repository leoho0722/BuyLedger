## ADDED Requirements

### Requirement: A fixture subject without a Swift comparison keeps its cases

When a fixture subject is no longer compared with a Swift implementation, the shared build SHALL record the number of its cases and SHALL fail when the fixture file contains a different number, so that a case cannot disappear unnoticed. The Kotlin comparison of the subject SHALL stay. When the expected order depends on the name ordering of the platform, a Swift test SHALL verify through the shared store that iOS produces the recorded order.

#### Scenario: A case is deleted

- **GIVEN** the `customer-rows` subject, whose Swift comparison has been removed
- **WHEN** one case is deleted from its fixture file
- **THEN** the shared build fails and names `customer-rows` with the expected and the actual number of cases

#### Scenario: Two customers with equal totals on iOS

- **GIVEN** the orders of the `customer-rows` case in which `Bob` and `Amy` have the same total spent
- **WHEN** they are stored in a shared database and the customers store reads them on iOS
- **THEN** the rows have the recorded order, with `Amy` before `Bob`
