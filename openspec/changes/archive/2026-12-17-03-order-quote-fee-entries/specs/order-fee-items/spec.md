## ADDED Requirements

### Requirement: Fees are brought in from the order source, the payment method combination, and new-order items

A new order SHALL start with one entry, with the origin other, for every fee item marked as applied to new orders, using the fee item's default value. Selecting an order source SHALL remove every entry whose origin is the order source and bring in the fees configured on the selected order source with that origin. Selecting a payment method SHALL remove every entry whose origin is the payment method and bring in the fees configured for the combination of the current order source and that payment method with that origin. A brought-in fee whose name matches an entry already on the order SHALL replace that entry and take the brought-in origin. A configured fee whose fee item no longer exists SHALL be skipped. An existing order SHALL keep its stored entries until the user changes its order source or payment method.

#### Scenario: Selecting the order source and payment method brings in their fees

- **GIVEN** the order source 蝦皮 is configured with 平台手續費 0.05 and accepts 信用卡 with 金流手續費 0.02, and 刷卡手續費 0.015 is applied to new orders
- **WHEN** the user creates a new order, selects 蝦皮 and then 信用卡
- **THEN** the order has 刷卡手續費 0.015 with the origin other, 平台手續費 0.05 with the origin order source, and 金流手續費 0.02 with the origin payment method

#### Scenario: A brought-in fee replaces a same-name entry

- **WHEN** an order already has a manually added 平台手續費 entry with the value 0.03, and the user selects an order source configured with 平台手續費 0.05
- **THEN** the order has a single 平台手續費 entry with the value 0.05 and the origin order source

### Requirement: Changing the order source keeps a payment method the new source accepts

When the order source changes, the payment method SHALL be kept if the new order source accepts it, and the entries whose origin is the payment method SHALL be replaced with the fees configured for the new combination. If the new order source does not accept the payment method, the payment method SHALL be cleared and every entry whose origin is the payment method SHALL be removed. Entries whose origin is other SHALL be kept in both cases.

#### Scenario: Switching between sources

- **GIVEN** 蝦皮 accepts 信用卡 with 金流手續費 0.02, 官網 accepts 信用卡 with 金流手續費 0.0275, and IG accepts only 銀行轉帳
- **WHEN** the user changes the order source of an order using 信用卡
- **THEN** the payment method and fees follow the table

##### Example: order source switches

| From | To | Payment method after | 金流手續費 after | 包材費 (other) |
| --- | --- | --- | --- | --- |
| 蝦皮 + 信用卡 | 官網 | 信用卡 | 0.0275 | kept |
| 蝦皮 + 信用卡 | IG | cleared | removed | kept |

### Requirement: Cost breakdowns show every fee item as its own segment

The order detail cost chart and the insights cost composition SHALL show each fee item as its own segment with its own legend entry, and SHALL include all three shipping amounts. The insights cost composition SHALL sum fee entries across the attributed orders by fee item name and SHALL include the foreign domestic shipping, so that its segments add up to the total cost. Segments with a zero amount SHALL be omitted. Fee item segments SHALL be ordered by fee item name, in the same order as the fee item lookup list. Each surface SHALL keep its existing colors for item cost and shipping, and SHALL assign fee item segments the surface's remaining palette colors in turn, repeating them when there are more fee items than colors; the green and red tones SHALL NOT be used for fee items. A fee item segment SHALL remain its own segment, with its own color and legend entry, even when its name equals the label of the item cost or a shipping amount. The order detail summary SHALL label the sum of all fee entries as the fee total rather than as handling fees.

#### Scenario: Insights segments add up to the total cost

- **GIVEN** two attributed orders with item cost 1000 and 500, foreign domestic shipping 33 and 0, and 包材費 entries of 30 each
- **WHEN** the insights cost composition is computed
- **THEN** it shows item cost 1500, foreign domestic shipping 33, and 包材費 60 as separate segments, and the sum of all segments equals the total cost of the two orders

#### Scenario: Fee item colors follow the name order

- **WHEN** the order detail cost chart shows four fee items
- **THEN** in fee item name order they are colored orange, teal, purple, and orange again, while item cost and the three shipping amounts keep accent, indigo, pink and yellow

#### Scenario: A fee item named like a fixed segment stays separate

- **GIVEN** an order with international shipping 320 and a fixed-amount fee entry named 國際運費 with the value 50
- **WHEN** the order detail cost chart is shown
- **THEN** it shows two segments labeled 國際運費, one of 320 in the international shipping color and one of 50 in the first fee item color, each with its own legend entry
