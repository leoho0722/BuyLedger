## MODIFIED Requirements

### Requirement: Row shows item details below the customer

The order list row SHALL display the order's item summary below the customer name and the date when one is shown, listing each item name on its own line. An order without items SHALL show a substitute item name in the interface language in place of the item names, and the substitute SHALL be the same on both platforms.

#### Scenario: Item summary rendering

- **WHEN** the order list renders a row for an order with one or more items
- **THEN** the item names appear below the customer name

#### Scenario: An order without items in the English interface

- **GIVEN** the interface language is English
- **WHEN** the order list renders a row for an order without items
- **THEN** the text below the customer name is in English
