## ADDED Requirements

### Requirement: Period-over-period ratios are rounded to ten decimal places

The Dashboard KPI deltas that divide the change by the previous period value, and the Insights trend ratio, SHALL be rounded to ten decimal places with halves rounded away from zero after that division, and before they are presented or compared. The margin delta, which subtracts two margins that are already rounded, SHALL NOT be rounded again. A comparison that is not presented because the previous period is zero SHALL remain absent.

#### Scenario: A negative ratio rounds away from zero

- **GIVEN** a previous period profit of 300 and a current period profit of 100
- **WHEN** the profit delta is computed
- **THEN** the delta is `-0.6666666667`

#### Scenario: A ratio that terminates within ten places

- **GIVEN** a previous period revenue of 200 and a current period revenue of 300
- **WHEN** the revenue delta is computed
- **THEN** the delta is `0.5`

### Requirement: The monthly goal percentage is computed exactly and truncated

The overview SHALL show the progress toward the monthly profit goal as a whole percentage computed with decimal arithmetic: the month's profit multiplied by 100 and divided by the goal, with the fraction discarded, limited to the range from 0 to 100. The percentage SHALL NOT be derived from a floating-point ratio; a floating-point ratio MAY be used only for the length of the progress bar. When no goal is set, the percentage SHALL be 0.

#### Scenario: A whole percentage is not reported one lower

- **GIVEN** a monthly goal of 10,000 and a profit of 2,900 this month
- **WHEN** the overview computes the goal percentage
- **THEN** the percentage is 29

#### Scenario: Goal percentages at the boundaries

- **WHEN** the overview computes the goal percentage for each row of the example
- **THEN** it shows the listed percentage

##### Example: goal percentages

| Profit | Goal | Percentage | Notes |
| ------ | ---- | ---------- | ----- |
| 5,700 | 10,000 | 57 | the exact value is a whole percentage |
| 999 | 1,000 | 99 | 99.9% is truncated, not rounded up |
| 1 | 3 | 33 | the quotient does not terminate |
| 2,000 | 1,000 | 100 | limited to 100 |
| -500 | 1,000 | 0 | a loss shows no progress |
| 2,000 | 0 | 0 | no goal is set |
