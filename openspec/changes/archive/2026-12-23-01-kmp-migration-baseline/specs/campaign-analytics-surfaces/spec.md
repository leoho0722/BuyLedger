## MODIFIED Requirements

### Requirement: Insights shows a per-campaign profit ranking

The insights view SHALL show a bar chart that ranks campaigns by profit, where each campaign's profit is computed by aggregating its member orders. Campaigns without member orders SHALL be excluded from the ranking. Campaigns with equal profit SHALL be ordered by name with the lookup name ordering, and by the Unicode scalar values of the names when that ordering finds them equal; campaigns with equal profit and the same name SHALL be ordered by the UTF-8 bytes of their identifiers, so that the order is the same on every load and on every platform.

#### Scenario: Profit ranking is shown

- **WHEN** at least one campaign has member orders
- **THEN** insights shows a bar chart of campaigns ranked by profit

##### Example: profit ranking order

- **GIVEN** campaigns with profits Camp-A=3000, Camp-B=1200, Camp-C=4500
- **WHEN** the ranking is computed
- **THEN** the bars appear in order Camp-C, Camp-A, Camp-B

#### Scenario: Campaigns with equal profit

- **GIVEN** campaigns with profits `Item 10` = 500, `Item 2` = 500 and `Tea` = 800
- **WHEN** the ranking is computed
- **THEN** the campaigns are listed as `Tea`, `Item 2`, `Item 10` with the ranks 1, 2 and 3

#### Scenario: Campaigns with equal profit and the same name

- **GIVEN** four stored campaigns named `Tea` with the identifiers `b`, `a2`, `A` and `a10`
- **WHEN** the ranking is computed
- **THEN** they are listed in the identifier order `A`, `a10`, `a2`, `b`

#### Scenario: Campaigns with equal profit whose names differ in Unicode form

- **GIVEN** two campaigns with equal profit, one named U+304C with the identifier `1` and one named U+304B U+3099 with the identifier `2`
- **WHEN** the ranking is computed
- **THEN** the campaign with the identifier `2` comes first, because U+304B is smaller than U+304C
