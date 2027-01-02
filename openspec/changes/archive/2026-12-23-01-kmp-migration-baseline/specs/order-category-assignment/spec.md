## ADDED Requirements

### Requirement: The category breakdown is ranked by profit with ties ordered by name

The Insights category breakdown SHALL list categories by accumulated profit in descending order. Categories with equal accumulated profit SHALL be ordered by their trimmed names with the lookup name ordering, and by the Unicode scalar values of the names when that ordering finds them equal, so that the order is the same on every load and on every platform.

#### Scenario: Two categories with equal profit

- **GIVEN** leaf orders whose categories accumulate profit `Item 10` = 500, `Item 2` = 500 and `snacks` = 800
- **WHEN** the Insights category breakdown is computed
- **THEN** the categories are listed as `snacks`, `Item 2`, `Item 10` in that order

#### Scenario: Recomputing keeps the order of tied categories

- **GIVEN** two categories with equal accumulated profit
- **WHEN** the category breakdown is computed twenty times from the same orders
- **THEN** every result lists the two categories in the same order
