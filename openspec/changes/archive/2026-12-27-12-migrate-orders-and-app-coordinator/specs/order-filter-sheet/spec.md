## MODIFIED Requirements

### Requirement: Search in the unified filter sheet filters only the category options

The unified filter sheet SHALL place its search field inside the category section, with the prompt `搜尋類別`, and the search SHALL filter category cells only. The search text SHALL NOT affect the date-period menu, the payment-method menu, or the `全部` row, which SHALL remain available regardless of the search text.

When the search text, after trimming whitespace and newlines, is non-empty, each category group SHALL show only the categories whose name contains the trimmed text using a case-insensitive, locale-aware comparison; a text made only of whitespace SHALL be treated as no search; both groups SHALL be displayed expanded while the search text is non-empty, and a group with no matching category SHALL be hidden. When no category in any group matches, the category section SHALL display an empty-state row beneath the `全部` row indicating that nothing matches the current search. Searching SHALL NOT change the pending category set: a selected category that the search hides SHALL remain selected.

The search text and the resulting filtered groups SHALL be part of the state of the order list rather than computed inside the sheet view, and the focus of the search field SHALL be held as required by the `keyboard-dismissal-paths` requirement "Focus state placement follows the existing project convention". The search field SHALL show a clear button while it has text, which empties the search text; pressing the return key SHALL dismiss the keyboard by clearing the focus; scrolling the sheet content SHALL also dismiss the keyboard.

#### Scenario: Search narrows the category groups and expands them

- **GIVEN** the unified filter sheet is open with categories `美妝`, `3C`, `零食` in the 開團中 group and `精品`, `食品`, `書籍` in the 已收單 group, and the 已收單 group is collapsed
- **WHEN** the user types `食` into the search field
- **THEN** the 開團中 group shows only `零食` and the 已收單 group shows only `食品`, and both groups are displayed expanded
- **AND** the date-period and payment-method menu rows and the `全部` row remain visible

#### Scenario: A group without matches is hidden

- **GIVEN** the same categories as above
- **WHEN** the user types `品`
- **THEN** the 開團中 group is hidden and the 已收單 group shows `精品` and `食品`

#### Scenario: Search with no matches shows the all row and an empty state

- **GIVEN** the unified filter sheet is open with available categories `["beauty", "snacks"]`
- **WHEN** the user types text that matches no available category
- **THEN** the category section shows the `全部` row and an empty-state row indicating no categories match
- **AND** no category group is shown

#### Scenario: The clear button empties the search

- **GIVEN** the unified filter sheet is open with the search text `食`
- **WHEN** the user taps the search field's clear button
- **THEN** the search text is empty and every category group is shown with its stored expansion

#### Scenario: Return dismisses the keyboard

- **GIVEN** the search field has focus
- **WHEN** the user presses the return key
- **THEN** the search field loses focus and the search text is kept

#### Scenario: Searching preserves hidden selections

- **GIVEN** the unified filter sheet is open with pending categories {`美妝`, `書籍`}
- **WHEN** the user types `食` and then clears the search text
- **THEN** the pending categories are still {`美妝`, `書籍`}
