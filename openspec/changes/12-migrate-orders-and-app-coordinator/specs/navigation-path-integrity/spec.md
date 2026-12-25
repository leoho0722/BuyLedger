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
