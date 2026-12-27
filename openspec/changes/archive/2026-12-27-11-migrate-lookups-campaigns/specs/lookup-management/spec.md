## MODIFIED Requirements

### Requirement: Lookup item management operations are preserved across platforms

The screens SHALL allow the user to add, rename or edit, and delete lookup items on iOS and iPadOS. The operations and their validation SHALL behave identically on both. Categories and reconciliation statuses SHALL be managed by one shared management store, and payment methods, order sources and fee items SHALL each have their own management store, which also holds the forms opened from its screen.

Every operation SHALL be written to the shared database first, and every list derived from lookup data (the management list and the order editor's selectable values) SHALL show the change only after that write has been committed. A failed write SHALL leave those lists exactly as they were before the operation, so that no consumer can select a value the database does not hold. How the change reaches the other consumers follows the requirement "Lookup data has a single source shared by every consumer".

A failed delete, and an edit form that cannot be opened because the item cannot be read or no longer exists, SHALL be reported as a one-time notice that the user dismisses and that disappears once dismissed. A failed add, rename or edit SHALL be stated on the form it was submitted from, which stays open with the user's input as required by the `shared-presentation-store` requirement "A form backed by a shared store closes only after its write has succeeded". A failed payment method correction, whether reading the affected orders or the atomic write fails, SHALL be stated on the payment method form in the same way, and SHALL leave both the payment method and the orders unchanged. None of these SHALL be written to the load-failure message shown above the list, which is reserved for the screen's initial load failing.

#### Scenario: Add a lookup item

- **WHEN** the user activates the toolbar add control and confirms a non-empty, trimmed name, and the write succeeds
- **THEN** the item is stored, the form closes, and the item appears in the list

#### Scenario: Rename a lookup item

- **WHEN** the user triggers rename on an item and confirms a non-empty name different from the original, and the write succeeds
- **THEN** the item is renamed, the form closes, and orders referencing the old name are updated

#### Scenario: Delete a lookup item

- **WHEN** the user triggers delete on an item, confirms, and the write succeeds
- **THEN** the item is removed from the database and from the list

#### Scenario: A failed operation leaves the list unchanged and states which operation failed

- **WHEN** the database rejects the write of an add, rename, delete, or payment method correction, or reading the orders affected by a payment method correction fails
- **THEN** the list and every consumer's selectable values are unchanged, the failure is stated where the table says, and no message is added above the list

##### Example: failure messages per operation

| Operation | List after failure | Where the failure is stated | Message |
| --------- | ------------------ | --------------------------- | ------- |
| add "手工藝品" to categories ["服飾"] | ["服飾"] | the add form, which stays open with "手工藝品" | 新增失敗，請稍後再試。 |
| rename "服飾" to "衣著" in ["服飾"] | ["服飾"], orders still reference "服飾" | the rename form, which stays open with "衣著" | 重新命名失敗，請稍後再試。 |
| delete "服飾" from ["服飾"] | ["服飾"] | a one-time notice | 刪除失敗，請稍後再試。 |
| correct "信用卡" to bank transfer, the atomic write fails | 信用卡 keeps its previous flags, orders unchanged | the payment method form, which stays open with the edited flags | 付款方式編輯失敗，請稍後再試。 |
| correct "信用卡", reading the affected orders fails | 信用卡 keeps its previous flags, orders unchanged | the payment method form, which stays open with the edited flags | 付款方式編輯失敗，請稍後再試。 |

#### Scenario: A rename writes the stored lookup and the stored orders in one transaction

- **WHEN** the user renames a lookup item
- **THEN** the stored lookup and every stored order that references the old name are updated in a single transaction, so either both reflect the new name or, if the write fails, both keep their previous state; on failure the list and every consumer still show the previous values, and the rename form stays open and states that the rename failed

##### Example: renames with a failing write

| Stored categories before | Stored orders before | Rename | Stored categories after | Stored orders after |
| ------------------------ | -------------------- | ------ | ----------------------- | ------------------- |
| ["服飾"] | A: 服飾 | 服飾 → 衣著 | ["服飾"] | A: 服飾 |
| ["服飾", "衣著"] | A: 服飾, B: 衣著 | 服飾 → 衣著 | ["服飾", "衣著"] | A: 服飾, B: 衣著 |

##### Example: a rename onto an existing name that succeeds

- **GIVEN** the stored categories are ["服飾", "衣著"] and order A references "服飾"
- **WHEN** the user renames "服飾" to "衣著" and the write succeeds
- **THEN** the stored categories are ["衣著"] and order A references "衣著"

#### Scenario: A notice that arrives while a form is open appears after the form closes

- **WHEN** a delete fails after the user has opened an add or edit form on the same screen
- **THEN** the notice is held until the form has closed and is then shown once; one that arrives while no form is open is shown immediately

##### Example: a delete that fails while the add form is open

- **GIVEN** the categories are ["服飾"], the user has confirmed deleting 服飾, and the user opens the add form before the write returns
- **WHEN** the write fails and the user then cancels the add form
- **THEN** the form shows no message about the delete, the notice 刪除失敗，請稍後再試。 appears after the form has closed, and the list stays ["服飾"]

#### Scenario: Dismissing a failure notice clears it

- **WHEN** the user dismisses a failure notice
- **THEN** the notice is gone, and it does not reappear on later successful operations

#### Scenario: The initial load failure stays above the list

- **WHEN** the screen's initial load of a lookup kind fails
- **THEN** the load-failure message is shown above the list until a later load succeeds, including while a retry is running

#### Scenario: iOS swipe-to-delete is retained

- **WHEN** the user swipes an item row on iOS or iPadOS
- **THEN** the swipe actions for delete and rename are available for categories and reconciliation statuses, and the swipe actions for delete and edit are available for payment methods, order sources and fee items

### Requirement: Lookup data has a single source shared by every consumer

The five lookup kinds — order source together with its fee and accepted payment method configuration, category, payment method, reconciliation status, and fee item — SHALL have the shared database as their one source, rather than being maintained as copies by each feature that reads them. A consumer SHALL derive its view of a lookup kind from the latest read of that source, and SHALL read it again after every committed change of the ledger.

Only the lookup side SHALL write lookup data: the management stores, and a lookup catalog feature that has no view of its own and serves the order screens while they are TCA features. The catalog feature SHALL keep the catalog it has read in one shared lookup store for those screens. The catalog feature SHALL store an option that the order editor adds, and SHALL read the five kinds from storage in one storage read before the orders are loaded: every request to load the orders, at launch or from a retry, SHALL first ask the catalog feature, which reads the five kinds unless it has already read all of them successfully, and the orders SHALL be loaded once it has finished. Within that read, a kind whose read fails SHALL keep its previous values while the other kinds are replaced, and the orders SHALL still be loaded afterwards. Order features SHALL hold the shared lookup store read-only and SHALL NOT read or write lookup storage themselves.

A lookup write SHALL change the lookup item, every order source configuration that refers to it, and every order that refers to it in one transaction, so that a change of one kind that alters another kind's configuration (such as deleting a payment method an order source accepts) reaches every consumer with the same read. When the catalog feature stores an option, the write SHALL also read the complete catalog at the end of the same transaction and the catalog feature SHALL adopt it as a whole. That read SHALL NOT tolerate a failing kind: when it fails, the whole write SHALL fail and leave the database unchanged, so that adopting the catalog as a whole never empties a kind.

Consistency SHALL NOT depend on hand-written synchronization between copies. A management screen SHALL NOT tell other features which names or orders its write changed; the consumers that hold orders or the catalog in memory SHALL read them again as defined by the `shared-presentation-store` requirement "Shared stores and TCA features see the same data", so that a derived list that unions lookup values with values used by orders does not contain the old name once that read has been applied.

#### Scenario: Renaming reaches every consumer once the write succeeds

- **WHEN** a lookup item of any kind is renamed and the write succeeds
- **THEN** the management list, the order editor's selectable values for that kind and the orders that referenced the old value show the new name once each of them has applied the read that follows the write

##### Example: renaming a category

- **GIVEN** the categories are ["美妝", "服飾"] and an in-memory order has categories ["美妝"]
- **WHEN** the user renames "美妝" to "彩妝保養" and the write succeeds
- **THEN** the stored categories are ["服飾", "彩妝保養"] and the stored order has categories ["彩妝保養"], and after the read that follows the write the management list, the order editor and the in-memory order show the same values

#### Scenario: A rename never leaves the old name reachable

- **WHEN** a lookup item is renamed and a selectable list unions lookup values with values already used by orders
- **THEN** that list does not contain the old name once the read that follows the write has been applied

#### Scenario: A failed rename rewrites no orders

- **WHEN** the database rejects a rename
- **THEN** the stored orders and the in-memory orders still reference the old name, and no consumer reads the ledger again because of it

#### Scenario: Adding inside the order editor is visible in management

- **WHEN** the user adds a lookup item from within the order editor
- **THEN** the item appears on that kind's management screen without relaunching the app

#### Scenario: The lookup catalog is read before the orders load

- **WHEN** the orders are requested to load, at launch or from a retry
- **THEN** the lookup catalog feature finishes reading the five lookup kinds from storage, or confirms it already has all of them, before the orders are loaded, and the order loading reads only the orders

##### Example: categories available in the first editor opened

- **GIVEN** the stored categories are ["服飾", "美妝"]
- **WHEN** the app launches and the user opens a new order editor as soon as the orders have loaded, without visiting the categories management screen
- **THEN** the editor's category list contains 服飾 and 美妝

##### Example: one kind fails to read

| Before the read | Read results | After the read |
| --------------- | ------------ | -------------- |
| categories [], payment methods [] | categories ["服飾"] succeeds, payment methods fails | categories ["服飾"], payment methods [], the orders are loaded, and the next orders load request reads the five kinds again |
| categories ["服飾"], payment methods ["信用卡"] after all five kinds were read successfully | no read runs | unchanged, and the orders are loaded |

#### Scenario: Order features cannot write the lookup store

- **WHEN** the order features are inspected
- **THEN** they declare the shared lookup store read-only and do not obtain the lookup service

#### Scenario: Deleting removes the value from every consumer

- **WHEN** a lookup item is deleted and the write succeeds
- **THEN** the order editor no longer offers it as a selectable value

#### Scenario: A write adopts the catalog read in its transaction

- **WHEN** the lookup catalog feature stores an option that the order editor adds, and the write succeeds
- **THEN** the shared lookup store equals the complete catalog read at the end of that write's transaction, which equals the catalog a separate read returns afterwards

#### Scenario: A failing catalog read fails the write

- **WHEN** the complete catalog read at the end of storing an option from the order editor fails
- **THEN** the write fails, the database and the shared lookup store keep their previous values, and the order editor reports that the option was not added

### Requirement: Adding a lookup kind is a compile-time obligation

The lookup-kind type SHALL cover the kinds that orders reference by name: order source, category, payment method, and reconciliation status. The differences between these kinds — how an order references a value of that kind, and how an order is rewritten when that value is renamed — SHALL be expressed on the lookup-kind type itself as exhaustive mappings, so that introducing a new kind fails to compile until those differences are supplied. Fee items SHALL NOT be a case of the lookup-kind type, because their rename and merge rewrite fee entries by a combination rule rather than by replacing a name.

Consumers SHALL NOT branch on lookup kind to perform these operations; they SHALL delegate to the kind. Introducing a new kind SHALL NOT require adding a parallel property, action case, or scope in the root feature.

Which table each lookup kind reads and writes SHALL be dispatched in one place inside the shared data module, as an exhaustive mapping over the kinds, so that a management store does not repeat a branch over the kinds for each operation. The shared management store SHALL accept only the kinds it manages, category and reconciliation status, so that it cannot be created for a kind that has its own management store. Renaming through that dispatch SHALL likewise cover only category and reconciliation status: order sources and payment methods SHALL be renamed only through the writes of their own editors, so that no entry point renames them without carrying their configuration.

#### Scenario: A new kind does not compile until its differences are supplied

- **WHEN** a new lookup kind is added to the lookup-kind type
- **THEN** compilation fails until that kind supplies how orders reference it, how orders are rewritten on rename, and which table it reads and writes

#### Scenario: Cascade contains no per-kind branching at the call site

- **WHEN** the cascade that rewrites orders after a rename is inspected
- **THEN** it delegates to the lookup kind and contains no branch over the set of kinds

### Requirement: Fee items have their own management screen

The app SHALL let the user manage fee items on their own lookup management screen with add, edit and delete operations, listed in name order and presented like the other lookup screens. Adding or editing a fee item SHALL present an editor with the name, the calculation (fixed amount or rate), the rate base (shown only for a rate), the rounding mode, the default value (entered as a percentage for a rate and as a TWD amount for a fixed amount), and whether the item is applied to new orders. The editor SHALL reject an empty name, a rate outside 0 to 100 percent, a negative fixed amount, and, when adding, a name that another fee item already uses, and SHALL keep the editor open with the reason shown; renaming onto an existing name follows the merge requirement instead. Changing the calculation of a fee item that any order source configuration refers to SHALL be refused, and the editor SHALL name the order sources that refer to it, so that a configured rate is never read as an amount or the reverse. A failed write SHALL be reported as for the other lookup operations: a failed add or edit on the editor, which stays open with the input, and a failed delete as a one-time notice.

#### Scenario: Add a fee item

- **WHEN** the user adds the fee item 包材費 as a fixed amount of 30 applied to new orders and confirms
- **THEN** 包材費 appears in the fee item list as a fixed amount of 30 applied to new orders

#### Scenario: Invalid values keep the editor open

- **WHEN** the user enters a rate of 120 percent and confirms
- **THEN** the fee item is not saved, the editor stays open, and it states that the rate must be between 0 and 100 percent

#### Scenario: A referenced fee item keeps its calculation

- **WHEN** 蝦皮 is configured with 平台手續費 5% and the user tries to change 平台手續費 from a rate to a fixed amount
- **THEN** the change is refused, the editor states that 蝦皮 uses 平台手續費, and 平台手續費 stays a rate

#### Scenario: Empty fee item list

- **WHEN** the fee item management screen is shown with no fee items
- **THEN** the screen shows the fee item empty title and description instead of an empty list

### Requirement: Order sources carry fees and accepted payment methods

For the order source kind, the per-item edit action SHALL be labeled "編輯" and SHALL present an order source editor with the name, the fees configured on the order source, and the payment methods it accepts, each with its own fees. Each configured fee SHALL name an existing fee item and carry a value entered the same way as that fee item's default value. Confirming SHALL write the name and the whole configuration together; a changed name SHALL cascade to orders referencing the old name as the rename action does today. The editor SHALL offer only existing fee items and existing payment methods, and SHALL NOT list the same payment method twice in the accepted list. A fee item SHALL NOT appear both in the order source's own fees and under any of its accepted payment methods, and SHALL appear at most once in each of those lists, so that bringing in fees, which applies the order source's own fees and the fees of one payment method, never has two sources for the same name. Different accepted payment methods MAY each carry the same fee item.

#### Scenario: Configure a platform fee and an accepted payment method

- **WHEN** the user edits 蝦皮, adds 平台手續費 5%, adds the accepted payment method 信用卡 with 金流手續費 2%, and confirms
- **THEN** 蝦皮 stores the fee 平台手續費 0.05 and accepts 信用卡 with 金流手續費 0.02

#### Scenario: Each accepted payment method carries its own value of the same fee item

- **WHEN** the user edits 蝦皮 to accept 信用卡 with 金流手續費 2% and 蝦皮錢包 with 金流手續費 1%, and confirms
- **THEN** the write succeeds, and 信用卡 keeps 金流手續費 0.02 while 蝦皮錢包 keeps 金流手續費 0.01

#### Scenario: A fee item on both the order source and a payment method is refused

- **WHEN** 蝦皮 has 平台手續費 5% on the order source and a write would also put 平台手續費 under its accepted payment method 信用卡
- **THEN** the editor does not offer 平台手續費 under 信用卡, the write is refused, and 蝦皮 keeps its previous configuration

#### Scenario: A failed configuration write leaves the source unchanged

- **WHEN** the database rejects the write of an order source edit
- **THEN** the order source keeps its previous name and configuration, and the editor stays open with the input and states that the edit was not saved

### Requirement: Lookup item count and empty state

The screen SHALL display the count of created items, and SHALL display an empty state with the kind-specific title and description when no items exist. Until the first successful read, the screen SHALL show neither the count nor the empty state, because it does not know yet whether items exist.

#### Scenario: Count is displayed

- **WHEN** the management screen is shown with one or more items
- **THEN** the screen displays the number of created items

#### Scenario: Empty state when no items exist

- **WHEN** the management screen is shown with no items
- **THEN** the screen displays the kind-specific empty title and description

#### Scenario: Items have not been read yet

- **WHEN** the management screen is shown before the first read succeeds, whether the read is still running or has failed
- **THEN** the screen shows neither a count nor the empty title and description

##### Example: the first read fails

- **GIVEN** the first read of the categories fails
- **WHEN** the category management screen is shown
- **THEN** the screen shows only the load-failure message, and shows no count and no empty category title
