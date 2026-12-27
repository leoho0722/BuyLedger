## MODIFIED Requirements

### Requirement: Selection has a single source of truth

A list's current navigation selection SHALL have one source of truth. Its selected row and displayed destination SHALL derive from the same feature-owned destination identity, including collapsed and side-by-side presentations. The order list and the campaign list SHALL NOT draw a highlight behind the row whose detail is displayed: the row SHALL look like the other rows and SHALL keep the selected trait for assistive technologies. Independent selected-detail states SHALL NOT coexist for different sizes. Root destination selection SHALL likewise highlight exactly one destination. Batch-operation selection SHALL remain a separate set of targets and SHALL NOT become a second current-detail identity.

#### Scenario: Sidebar highlights exactly one row

- **GIVEN** campaigns is selected in the root sidebar
- **WHEN** the user selects orders
- **THEN** only the orders root row is highlighted

#### Scenario: The selected campaign row looks like the other rows

- **GIVEN** the campaigns feature shows the list and detail side by side without keyboard focus
- **WHEN** the user selects the campaign `四月韓國團`
- **THEN** the detail column shows `四月韓國團` and its row has the same background as the unselected rows
- **AND** assistive technologies announce only that campaign row as selected

#### Scenario: The same order survives both directions of a resize

- **GIVEN** order `BL-2604-017` is opened in collapsed navigation
- **WHEN** the user expands the window, selects `BL-2604-015`, then collapses the window
- **THEN** the final detail and row-selection state identify only `BL-2604-015`
- **AND** no independent expanded-detail state restores `BL-2604-017`

#### Scenario: Batch targets do not change the current detail

- **GIVEN** order `BL-2604-017` is the current detail
- **WHEN** the user adds other orders to the batch-selection set
- **THEN** those batch targets are represented independently and the current detail remains `BL-2604-017`

#### Scenario: The selected order row looks like the other rows

- **GIVEN** the orders feature shows the list and detail side by side without keyboard focus
- **WHEN** the user selects an order
- **THEN** the detail column shows that order and its row has the same background as the unselected rows
- **AND** assistive technologies still announce that row as selected

### Requirement: Order filtering preserves only a matching destination

After an order search, filter update or date context refresh, the orders feature SHALL retain its current destination and detail state if that order remains in the resulting list. If it is excluded, the feature SHALL clear the destination without selecting a replacement. This rule SHALL apply to the existing search, status, date, category and payment filters and to clearing filters. Cross-feature customer navigation SHALL set the existing search text and follow the same result-based selection rule; it SHALL NOT introduce a separate customer or campaign filter. A filter update with no current destination SHALL leave it unselected. The list and destination validity SHALL use the same filtered result. A date context update SHALL clear the current destination only when that update newly excludes its order, whether the update was caused by the list appearing, a retry, a return to the orders tab, a return to the foreground or a significant time change. An order that was already excluded before the update SHALL be retained, and the next search or filter update SHALL check it again and clear the destination only if it is still excluded.

#### Scenario: Customer navigation uses the existing search result

- **GIVEN** an order for Mika is the current destination
- **WHEN** the customer list delegates navigation to Joyce
- **THEN** the existing orders search text becomes `Joyce` through the shared navigation operation
- **AND** the previous destination is retained only if it matches that resulting search; otherwise it is cleared without selecting the first result

#### Scenario: Filtering retains or clears the current order deterministically

- **GIVEN** `BL-2604-017` belongs to Mika and is the current order
- **WHEN** search is changed to `Mika`, then to a query excluding that order, then cleared
- **THEN** the first update retains the existing detail state, the second clears it and the third leaves no selection

##### Example: selection after a filter update

| Current destination | Filtered IDs | Result |
| --- | --- | --- |
| BL-2604-017 | BL-2604-015, BL-2604-017 | Retain BL-2604-017 and its detail state |
| BL-2604-017 | BL-2604-015 | Clear destination |
| BL-2604-017 | empty | Clear destination |
| none | BL-2604-015, BL-2604-017 | Remain unselected |

#### Scenario: Regular detail column clears when search excludes the shown order

- **GIVEN** the orders feature shows the list and detail side by side with `UITEST-MRG-001` open in the detail column
- **WHEN** the user types `ZZZ-NO-SUCH-ORDER` into the orders search field so that no order matches
- **THEN** the detail column shows the empty selection prompt instead of `UITEST-MRG-001`
- **AND** the list selection binding does not restore `UITEST-MRG-001` while the search still excludes it

#### Scenario: Date context refresh clears an order excluded by a date filter

- **GIVEN** the `this month` date filter is applied and `BL-2604-017` dated 2026-04-24 is the current order
- **WHEN** the app returns to the foreground or the system reports a significant time change and the date context is refreshed
- **THEN** the current order is retained if the refreshed period still includes it and cleared otherwise without selecting another order
- **AND** a customer or category deep link applies its new filter before checking the current order
- **AND** an order already excluded before the refresh, such as after its status changed outside the filter, is not cleared by the refresh

##### Example: current order after a date context refresh

| Date filter | Current destination | Refreshed date | Result |
| --- | --- | --- | --- |
| this month | BL-2604-017 (2026-04-24) | 2026-04-30 | Retain BL-2604-017 and its detail state |
| this month | BL-2604-017 (2026-04-24) | 2026-05-01 | Clear destination |
| all time | BL-2604-017 (2026-04-24) | 2026-05-01 | Retain BL-2604-017 and its detail state |

#### Scenario: The list updates its date context when it appears

- **GIVEN** the `this month` date filter is applied, `BL-2604-017` dated 2026-04-24 is the current order and the date context of the list is 2026-04-30
- **WHEN** the list appears again on 2026-05-01 and updates its date context
- **THEN** the destination is cleared without selecting another order, because this update newly excludes `BL-2604-017`
- **AND** an order that was already excluded before the update, such as after its status changed outside the filter, is retained, and the next search or filter update clears the destination only if the order is still excluded




---
