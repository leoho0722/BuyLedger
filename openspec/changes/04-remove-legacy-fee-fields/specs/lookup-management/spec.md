## MODIFIED Requirements

### Requirement: Payment method editing via the editor sheet

For the payment method kind, the per-item edit action SHALL be labeled "編輯" and SHALL present the payment method editor pre-filled with the item's current name, cardless flag, and bank-transfer flag. Confirming SHALL apply the edited name and flags authoritatively: changing the name SHALL rename the item and cascade to orders referencing the old name, and the cardless and bank-transfer flags SHALL be set to exactly the user's selection — including clearing a previously-set flag. The edit action SHALL be available from every per-item entry point that previously offered rename (iOS swipe, iOS context menu). The category and reconciliation status kinds SHALL retain the rename-only action labeled "重新命名"; the order source and fee item kinds offer "編輯" through their own editors. The payment method editor SHALL NOT offer a cash-on-delivery flag.

Applying flags authoritatively SHALL extend to orders already using the payment method. The flags govern how an order's finances are computed, so leaving existing orders on the previous flags would keep computing them from a state the user has just corrected. Existing orders SHALL therefore be recomputed using the same normalization the order editor applies, and SHALL be written together with the lookup update so that a failure applies neither.

The orders recomputed SHALL be the stored orders that use the payment method when the write runs, read inside the same transaction as the lookup update, so that the recomputation never overwrites an order with values read earlier and does not depend on whether the orders have been loaded into memory. Once the write succeeds, every in-memory order among them SHALL be replaced with the order that write produced.

Because recomputation rewrites stored values of existing orders and cannot be undone, it SHALL be confirmed before it runs. The confirmation SHALL state how many stored orders use the payment method when the edit is requested. Declining SHALL leave both the orders and the lookup flags unchanged, so that the lookup and the orders never disagree. An edit that leaves the flags unchanged, or that no stored order uses, SHALL be written without confirmation.

#### Scenario: Edit a payment method's name and flags

- **WHEN** the user activates "編輯" on a payment method, changes its name, and confirms
- **THEN** the payment method is renamed, orders referencing the old name are updated, and its cardless and bank-transfer flags reflect the user's selection

#### Scenario: The editor has no cash-on-delivery flag

- **WHEN** the user activates "編輯" on a payment method
- **THEN** the editor offers the name, the cardless flag, and the bank-transfer flag, and no cash-on-delivery flag

#### Scenario: Confirmation states the blast radius

- **WHEN** a flag change would affect existing orders
- **THEN** the confirmation states the number of orders that will be recomputed

#### Scenario: Declining leaves everything unchanged

- **WHEN** the user declines the recomputation confirmation
- **THEN** neither the orders nor the payment method's flags are changed

#### Scenario: Recomputation and lookup update are atomic

- **WHEN** persistence fails while recomputing affected orders
- **THEN** neither the orders nor the payment method's flags are changed

#### Scenario: Clearing the cardless flag clears dependent amounts

- **WHEN** the user clears the cardless flag on a payment method that orders already use, and confirms
- **THEN** those orders' cardless deduction and supplement amounts become zero, matching what the order editor would produce

#### Scenario: Recomputation reads the orders stored when the write runs

- **WHEN** the user confirms a flag change on a payment method
- **THEN** the orders recomputed are the stored orders using that payment method at the time of the write, including any that are not held in memory

##### Example: orders not yet loaded into memory

- **GIVEN** stored orders A and B use "無卡" with cardless deductions of 100 and 50, 無卡 has the cardless flag, and the in-memory orders are empty because loading has not finished
- **WHEN** the user clears the cardless flag on 無卡, the confirmation states 2 orders, and the user confirms
- **THEN** stored orders A and B are both recomputed with their cardless deduction and supplement amounts set to zero, and 無卡 no longer has the cardless flag

### Requirement: Lookup item management operations are preserved across platforms

The screens SHALL allow the user to add, rename or edit, and delete lookup items on iOS and iPadOS. The operations and their validation SHALL behave identically on both. Categories and reconciliation statuses SHALL write through the shared lookup management feature, and payment methods, order sources and fee items SHALL each write through their own management feature.

Each operation SHALL update the shared lookup store, and therefore every list derived from it (the management list and the order editor's selectable values), as part of the same state update, rather than through separate synchronization performed by the root feature. Rewriting the orders held in memory after a rename is not part of that update; it follows the requirement "Lookup data has a single source shared by every consumer". Every operation SHALL be written to the store first, and the shared lookup state SHALL change only after that write succeeds; a failed write SHALL leave the shared lookup state exactly as it was before the operation, so that no consumer can select a value the store does not hold.

A failed add, rename, or delete SHALL be reported as a one-time notice that the user dismisses and that disappears once dismissed. A failed payment method correction, whether sampling the affected orders or the atomic write fails, SHALL be reported the same way, and SHALL leave both the payment method and the orders unchanged. It SHALL NOT be written to the load-failure message shown above the list, which is reserved for the screen's initial load failing.

When a lookup management screen cannot be resolved for a requested kind, the screen SHALL present the existing load-failure view rather than rendering blank, so that a resolution failure is visible rather than silent.

#### Scenario: Add a lookup item

- **WHEN** the user activates the toolbar add control and confirms a non-empty, trimmed name, and the write succeeds
- **THEN** the item is added through the management feature and appears in the list

#### Scenario: Rename a lookup item

- **WHEN** the user triggers rename on an item and confirms a non-empty name different from the original, and the write succeeds
- **THEN** the item is renamed through the management feature and orders referencing the old name are updated

#### Scenario: Delete a lookup item

- **WHEN** the user triggers delete on an item, confirms, and the write succeeds
- **THEN** the item is removed through the management feature

#### Scenario: A failed operation leaves the list unchanged and shows a one-time notice

- **WHEN** the store rejects the write of an add, rename, delete, or payment method correction, or reading the orders affected by a payment method correction fails
- **THEN** the list and every consumer's selectable values are unchanged, a dismissible notice states which operation failed, and no message is added above the list

##### Example: failure notices per operation

| Operation | List after failure | Notice message |
| --------- | ------------------ | -------------- |
| add "手工藝品" to categories ["服飾"] | ["服飾"] | 新增失敗，請稍後再試。 |
| rename "服飾" to "衣著" in ["服飾"] | ["服飾"], orders still reference "服飾" | 重新命名失敗，請稍後再試。 |
| delete "服飾" from ["服飾"] | ["服飾"] | 刪除失敗，請稍後再試。 |
| correct "信用卡" to bank transfer, the atomic write fails | 信用卡 keeps its previous flags, orders unchanged | 付款方式編輯失敗，請稍後再試。 |
| correct "信用卡", reading the affected orders fails | 信用卡 keeps its previous flags, orders unchanged | 付款方式編輯失敗，請稍後再試。 |

#### Scenario: A rename writes the stored lookup and the stored orders in one transaction

- **WHEN** the user renames a lookup item
- **THEN** the stored lookup and every stored order that references the old name are updated in a single save, so either both reflect the new name or, if the save fails, both keep their previous state; on failure the list and every consumer still show the previous values, a one-time notice states that the rename failed, and no rename delegate action is emitted

##### Example: renames with a failing save

| Stored categories before | Stored orders before | Rename | Stored categories after | Stored orders after |
| ------------------------ | -------------------- | ------ | ----------------------- | ------------------- |
| ["服飾"] | A: 服飾 | 服飾 → 衣著 | ["服飾"] | A: 服飾 |
| ["服飾", "衣著"] | A: 服飾, B: 衣著 | 服飾 → 衣著 | ["服飾", "衣著"] | A: 服飾, B: 衣著 |

##### Example: a rename onto an existing name that succeeds

- **GIVEN** the stored categories are ["服飾", "衣著"] and order A references "服飾"
- **WHEN** the user renames "服飾" to "衣著" and the save succeeds
- **THEN** the stored categories are ["衣著"] and order A references "衣著"

#### Scenario: A notice that is ready while the form is closing appears after the form closes

- **WHEN** an add, rename, or payment method edit is submitted from its form, and the write failure notice or the retroactive confirmation is ready before the form has finished closing
- **THEN** the notice or confirmation is held until the form has closed and is then shown once; one that becomes ready after the form has closed is shown immediately

##### Example: an add that the store rejects immediately

- **GIVEN** the categories are ["服飾"] and the store rejects every write without delay
- **WHEN** the user submits "失敗類別" from the add form
- **THEN** the form closes first, the notice 新增失敗，請稍後再試。 then appears, and the list stays ["服飾"]

#### Scenario: Dismissing a failure notice clears it

- **WHEN** the user dismisses a write-failure notice
- **THEN** the notice is gone, and it does not reappear on later successful operations

#### Scenario: The initial load failure stays above the list

- **WHEN** the screen's initial load of a lookup kind fails
- **THEN** the load-failure message is shown above the list until a later load succeeds

#### Scenario: iOS swipe-to-delete is retained

- **WHEN** the user swipes an item row on iOS or iPadOS
- **THEN** the swipe actions for delete and rename are available for categories and reconciliation statuses, and the swipe actions for delete and edit are available for payment methods, order sources and fee items

#### Scenario: An unresolvable management screen is visibly failed, not blank

- **WHEN** the management screen for a requested lookup kind cannot be resolved
- **THEN** the load-failure view is shown instead of an empty screen
