## ADDED Requirements

### Requirement: Payment method selection depends on the order source

The order editor's payment method row SHALL be disabled until an order source is selected, and its picker SHALL list only the payment methods the selected order source accepts. When the payment method is cleared because the new order source does not accept it, the row SHALL show the placeholder "請選擇". Adding a new payment method from the picker SHALL add it to the payment method lookup and to the current order source's accepted payment methods; when the name already exists in the payment method lookup, it SHALL only be added to the accepted payment methods, and the existing payment method's flags SHALL NOT be changed. When the order's order source is no longer in the order source lookup, adding a payment method from the picker SHALL recreate that order source's record accepting the added payment method. An existing order whose payment method is not accepted by its order source SHALL be shown with its stored payment method and fees unchanged.

#### Scenario: No order source, no payment method

- **WHEN** the user opens a new order and has not selected an order source
- **THEN** the payment method row cannot be activated

#### Scenario: The picker lists only accepted payment methods

- **GIVEN** 蝦皮 accepts 信用卡 and 蝦皮錢包, and the payment method lookup also contains 銀行轉帳
- **WHEN** the user selects 蝦皮 and opens the payment method picker
- **THEN** the picker lists 信用卡 and 蝦皮錢包 and does not list 銀行轉帳

#### Scenario: A payment method added from the picker is accepted by the current source

- **WHEN** the user selects 官網, opens the payment method picker, and adds 街口支付
- **THEN** 街口支付 is added to the payment method lookup and to 官網's accepted payment methods, and is selected on the order

#### Scenario: An unconfigured combination on an existing order is shown as stored

- **WHEN** the user opens an existing order whose order source IG does not accept its payment method 信用卡
- **THEN** the editor shows 信用卡 and the order's stored fee entries unchanged

### Requirement: The order editor groups fee entries by origin

The order editor SHALL show the entries whose origin is the order source or the payment method in a fees section, and the entries whose origin is other in an other costs section. Each entry SHALL show its name and an editable value, entered as a percentage for a rate and as a TWD amount for a fixed amount, and SHALL be removable. The other costs section SHALL let the user add a fee item from the fee item lookup that is not yet on the order, using the fee item's default value and the origin other. Changing a value SHALL mark the editor as dirty in the same way as the other fields.

#### Scenario: Entries appear in the section of their origin

- **WHEN** an order has 平台手續費 from the order source, 金流手續費 from the payment method, and 刷卡手續費 and 包材費 with the origin other
- **THEN** the fees section lists 平台手續費 and 金流手續費, and the other costs section lists 刷卡手續費 and 包材費

#### Scenario: Adding an other cost offers only fee items not yet on the order

- **WHEN** the order already has 刷卡手續費 and the user opens the add action of the other costs section
- **THEN** the offered fee items exclude 刷卡手續費, and choosing 包材費 adds a 包材費 entry with its default value

## MODIFIED Requirements

### Requirement: The order editor receives its option lists when it is created

Every entry point that opens the order editor — a new order from the orders tab, a new order from the overview, editing an existing order, and a merge confirmation — SHALL supply the order sources together with their fee and accepted payment method configurations, the categories, payment methods, reconciliation statuses, fee items and currency codes when it creates the editor, built by one shared construction from the data the app already holds. The lookup lists SHALL be the same lists the orders tab offers for that kind, including values already used by existing orders. When the currency list the app loads from its cache at launch is non-empty, the currency codes SHALL come from that list; behavior while that list is empty is unchanged by this requirement. The editor SHALL NOT fetch any option list from storage when it appears; loading the photos of an existing order is not an option list and remains part of the editor.

#### Scenario: The overview and the orders tab open the editor with the same options

- **GIVEN** the categories 美妝 and 服飾 and the order sources IG and LINE are loaded
- **WHEN** the user opens a new order from the overview, and separately opens a new order from the orders tab
- **THEN** both editors offer the categories 美妝 and 服飾 and the order sources IG and LINE

#### Scenario: Showing the editor reads no option data from storage

- **GIVEN** a test renders the order editor for a new order, or for an existing order whose photos are already loaded, with no data service overridden
- **WHEN** the editor appears
- **THEN** no option-list service is called, so the full snapshot test class completes without an unimplemented-dependency issue from the order editor

#### Scenario: Currency codes come from the list loaded at launch

- **GIVEN** the cached currency list contains TWD, JPY and EUR
- **WHEN** the user opens a new order after launch
- **THEN** the currency picker offers TWD, JPY and EUR

### Requirement: Fee rate percentages keep the value the user entered

The order editor SHALL convert the value of a rate fee entry entered as a percentage to its stored fraction with decimal arithmetic, so that for an entry from 0 to 100 with at most two decimal places the stored rate is exactly the entered percentage divided by one hundred and redisplaying it shows the entered value. An entry with more than two decimal places SHALL be stored rounded half away from zero to two decimal places of the percentage, and the field SHALL display the same rounded value. Showing a rate without the user changing it SHALL NOT alter the draft. Entries outside 0 to 100 keep the existing behavior of being clamped to that range when the order is saved.

#### Scenario: A two-decimal percentage is stored exactly

- **WHEN** the user enters 4.56 in the value field of the 刷卡手續費 rate entry
- **THEN** the draft's 刷卡手續費 entry value is exactly 0.0456 and the field shows 4.56

##### Example: percentage entry

| Entered percentage | Stored rate |
| --- | --- |
| 4.56 | 0.0456 |
| 1.5 | 0.015 |
| 2.8 | 0.028 |
| 4.567 | 0.0457 |
| 4.565 | 0.0457 |

#### Scenario: Viewing a rate field without editing it leaves the draft unchanged

- **WHEN** the user moves focus into the value field of the 平台手續費 rate entry and out again without typing
- **THEN** the draft is unchanged and the editor is not dirty

### Requirement: The order editor refuses to save until the required fields are filled

The order editor SHALL save only when the customer name and the order source are non-empty after trimming whitespace and at least one category is non-empty after trimming. After a change of order source has cleared the payment method, the order editor SHALL also refuse to save until a payment method is selected again; an order whose payment method was empty before the order source changed is not affected by this condition. When a save is requested while any of these conditions is unmet, nothing SHALL be written and the editor SHALL stay open, regardless of whether the request came from the enabled save button or from any other path.

#### Scenario: A save request with a missing required field writes nothing

- **GIVEN** a new order whose customer name is "林書宇" and whose order source is empty
- **WHEN** a save is requested
- **THEN** no order is written and the editor stays open

#### Scenario: A complete draft is saved once

- **GIVEN** a new order with customer name "林書宇", order source "IG" and category "美妝"
- **WHEN** a save is requested
- **THEN** the order is written exactly once and the editor closes

#### Scenario: A payment method cleared by a source change must be chosen again

- **GIVEN** an existing order with order source 蝦皮 and payment method 信用卡, and Instagram accepts only 銀行轉帳
- **WHEN** the user changes the order source to Instagram and requests a save
- **THEN** the payment method row shows "請選擇", no order is written, and the editor stays open
- **AND WHEN** the user then selects 銀行轉帳 and requests a save
- **THEN** the order is written with order source Instagram and payment method 銀行轉帳
