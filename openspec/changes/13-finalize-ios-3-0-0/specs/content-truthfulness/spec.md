## MODIFIED Requirements

### Requirement: Absent data is presented as absent, not as zero

When a calculation cannot be performed because its input data is unavailable, the interface SHALL present an empty state rather than rendering the calculation's layout populated with zero values. Derived amounts SHALL be shown as a placeholder dash, and proportional indicators such as progress bars SHALL NOT be drawn at zero. A chart of shares whose total is zero SHALL be replaced by a sentence that says there is no data for it, and assistive technologies SHALL NOT read it as a chart.

#### Scenario: Quote shows an empty state without a usable rate

- **WHEN** the quote screen is presented and no usable exchange rate is available
- **THEN** the suggested price and estimated profit display a placeholder dash, the cost breakdown is replaced by an empty state explaining that the calculation cannot be performed, and no zero-valued progress bars are drawn

#### Scenario: Quote calculates normally when a rate is available

- **WHEN** a usable exchange rate is available
- **THEN** the quote screen renders the suggested price, estimated profit, and cost breakdown as it did before this change

#### Scenario: A cost breakdown without costs

- **GIVEN** none of the orders that the statistics count has a cost of any kind
- **WHEN** the insights screen shows the cost structure
- **THEN** the card states that there is no cost data, and shows neither a ring nor a total of zero
