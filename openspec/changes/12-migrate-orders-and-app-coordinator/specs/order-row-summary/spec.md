## RENAMED Requirements

FROM: ### Requirement: Row first line shows customer and order date
TO: ### Requirement: Row starts with the customer and shows the order date where rows are not grouped by day

FROM: ### Requirement: Row second line shows item details
TO: ### Requirement: Row shows item details below the customer

FROM: ### Requirement: Row third line shows product category as a tag
TO: ### Requirement: Row shows the product categories as one tag

- FROM: `### Requirement: Optional charged-amount trailing variant`
- TO: `### Requirement: The order row has a status variant and a charged-amount variant`

## MODIFIED Requirements

### Requirement: Row starts with the customer and shows the order date where rows are not grouped by day

The leading column of the order list row SHALL start with the customer name. A host whose rows are not already grouped or titled by day (the recent orders on the dashboard) SHALL show the localized short order date (month and day) on its own line below the customer name. A host that groups its rows by day, and the merge candidate list, SHALL omit the date from the row. The row SHALL NOT display the order number or any order number suffix. The customer name SHALL wrap instead of being truncated.

The order status SHALL appear as a badge in the trailing column together with the revenue and the profit. At accessibility text sizes the trailing column SHALL move below the leading column.

#### Scenario: A row in a list grouped by day

- **WHEN** the order list renders the rows of one day under that day's section title
- **THEN** each row starts with the customer name and shows no date
- **AND** the status badge, the revenue and the profit appear in the trailing column
- **AND** the row shows no order number and no order number suffix

#### Scenario: A row in a list that is not grouped by day

- **WHEN** the dashboard renders its recent orders
- **THEN** each row shows the customer name and, on the line below it, the order's short date

### Requirement: Row shows item details below the customer

The order list row SHALL display the order's item summary below the customer name and the date when one is shown, listing each item name on its own line.

#### Scenario: Item summary rendering

- **WHEN** the order list renders a row for an order with one or more items
- **THEN** the item names appear below the customer name

### Requirement: Row shows the product categories as one tag

The order list row SHALL display the order's categories below the item summary as one neutral badge that contains a tag icon followed by the category names joined by "、". The badge text SHALL wrap when it does not fit on one line. When the category list is empty, or every element trims to whitespace, the row SHALL NOT render the badge.

#### Scenario: Category present

- **WHEN** the order's category list contains at least one non-whitespace name
- **THEN** the badge shows a tag icon followed by the category names joined by "、"

#### Scenario: Category absent

- **WHEN** the order's category list is empty or every element is whitespace after trimming
- **THEN** the row renders neither the badge nor a standalone tag icon

##### Example: category rendering by value

| order.categories | Badge rendered |
| --- | --- |
| ["服飾"] | tag icon and "服飾" |
| ["服飾", "美妝"] | tag icon and "服飾、美妝" |
| [] | not rendered |
| ["   "] | not rendered |

### Requirement: The order row has a status variant and a charged-amount variant

The order row component SHALL offer two trailing-column variants, and every host SHALL state which one it uses: the status badge with the revenue and the profit for the order list and the dashboard, and the order's charged amount with a charged-amount caption label for the merge candidate list. The variant SHALL NOT change the leading column (avatar, customer name, the date when the host shows it, item summary, category tag).

#### Scenario: Charged-amount variant

- **WHEN** a host renders the order row with the charged-amount trailing variant
- **THEN** the trailing column shows the order's charged amount and the charged-amount label, and the leading column renders identically to the status variant with the same date setting

#### Scenario: Status variant

- **WHEN** a host renders the order row with the status variant
- **THEN** the trailing column shows the status badge, the revenue, and the profit




---
