## MODIFIED Requirements

### Requirement: The order editor receives its option lists when it is created

Every entry point that opens the order editor (a new order from the orders tab, a new order from the overview, a new order from a campaign, editing an existing order, and a merge confirmation) SHALL create the editor's shared store through one factory with only what the entry point decides, such as the order to edit, the campaign to preselect or the orders to merge, and SHALL NOT supply option lists of its own. The store SHALL read the order sources together with their fee and accepted payment method configurations, the categories, payment methods, reconciliation statuses and fee items from the one lookup source, and the currency codes from the currency list cached on the device. The lookup lists SHALL be the same lists the orders tab offers for that kind, including values already used by existing orders. When the cached currency list is non-empty, the currency codes SHALL come from that list; behavior while that list is empty is unchanged by this requirement.

The form SHALL NOT appear before the order sources, payment methods and fee items have been read, because the fees and the cardless amounts of the draft depend on them; when any of them cannot be read, the editor SHALL show a load failure with a retry instead of a form. When the categories or the reconciliation statuses have never been read, the form SHALL still open and be saveable, and SHALL state that the options could not be read, with a retry. A kind that is read again while the form is open SHALL replace the options of that kind only, a kind whose read fails SHALL keep its options, and neither SHALL change what the user entered. When the selected payment method is renamed or removed while the form is open, the form SHALL keep the classification that it last read for that name, so that saving does not clear the cardless deduction, the supplementary payment or the reconciliation status.

#### Scenario: The overview and the orders tab open the editor with the same options

- **GIVEN** the categories 美妝 and 服飾 and the order sources IG and LINE are loaded
- **WHEN** the user opens a new order from the overview, and separately opens a new order from the orders tab
- **THEN** both editors offer the categories 美妝 and 服飾 and the order sources IG and LINE

#### Scenario: Payment methods that cannot be read keep the form closed

- **GIVEN** reading the payment methods fails
- **WHEN** the user opens a new order
- **THEN** the editor shows a load failure with a retry and no form

#### Scenario: Categories that were never read are reported in the form

- **GIVEN** reading the categories fails
- **WHEN** the user opens a new order
- **THEN** the form appears with a notice that the options could not be read and a retry, and an order with every required field can be saved

#### Scenario: Removing the selected payment method elsewhere keeps the payment fields

- **GIVEN** an open form of an order paid by the cardless method 無卡分期, with a deduction, a supplementary payment and a reconciliation status
- **WHEN** 無卡分期 is removed from the lookups and the user changes only the notes and saves
- **THEN** the stored order keeps the deduction, the supplementary payment and the reconciliation status

#### Scenario: Options read again keep the user's input

- **GIVEN** the editor offers the categories 玩具 and 食品 and the reconciliation status 待對帳, and the user has entered the customer name 新名稱
- **WHEN** the lookups are read again, the categories contain only 書籍, and reading the reconciliation statuses fails
- **THEN** the editor offers the category 書籍 and the reconciliation status 待對帳, and the customer name is still 新名稱

#### Scenario: Currency codes come from the list loaded at launch

- **GIVEN** the cached currency list contains TWD, JPY and EUR
- **WHEN** the user opens a new order after launch
- **THEN** the currency picker offers TWD, JPY and EUR
