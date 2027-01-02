# order-campaign-assignment Specification

## Purpose

TBD - created by archiving change 'add-campaign-management'. Update Purpose after archive.

## Requirements

### Requirement: The order editor selects from existing campaigns only

The system SHALL let the order editor choose among existing campaigns only, and SHALL NOT create a new campaign from within the order editor. The editor's selectable campaign list SHALL include only campaigns whose status is ongoing, EXCEPT that any campaign already assigned to the order being edited (a single order's existing campaign, or a campaign carried in from the source orders of a merge) SHALL remain selectable even when its status is closed, so an existing assignment is never dropped by the editor. The unassigned (未歸團) option SHALL always be available. An entry point that opens the editor (a new order opened from the orders tab or the overview, editing an existing order, or a merge confirmation) SHALL NOT supply a campaign list; the editor's shared store SHALL read the campaigns from the shared database and SHALL evaluate automatic closing against the injected current time and the ledger calendar each time it receives them, so every entry point presents the same filtered list. Until the campaigns have been read, the selector SHALL offer no campaign other than the ones the form already holds; when they have never been read because the read failed, the form SHALL still open and be saveable, and SHALL state that the options could not be read, with a retry. In merge contexts (a merge confirmation draft, or editing an order whose merged-source list is non-empty), the editor SHALL offer a multi-select campaign picker: tapping a row toggles its selection without dismissing the sheet, and the sheet provides an explicit done action. For every other order, the editor SHALL keep the existing single-select campaign selector with an unassigned option, and the selection SHALL be stored as a one-element campaign list (unassigned as an empty list). An empty selection SHALL be valid and displayed as unassigned (未歸團) on the campaign trigger row; a non-empty multi-selection SHALL be displayed joined by "、".

#### Scenario: Only ongoing campaigns are offered

- **WHEN** the user opens the campaign selector on an order that carries no closed campaign
- **THEN** the selector lists the unassigned option plus only the campaigns whose status is ongoing, and omits every closed campaign

##### Example: closed campaigns filtered out, assigned closed campaign kept

| Existing campaigns (status)                          | Order's current campaigns | Selectable options besides 未歸團 |
| ---------------------------------------------------- | ------------------------- | --------------------------------- |
| May-JP (ongoing), April-KR (closed)                  | []                        | May-JP                            |
| May-JP (ongoing), April-KR (closed)                  | [April-KR]                | April-KR, May-JP                  |
| June-US (ongoing), May-JP (ongoing), April-KR (closed) | []                      | June-US, May-JP                   |

#### Scenario: An already-assigned closed campaign stays selectable

- **WHEN** the user edits an order assigned to "April-KR" whose status is now closed
- **THEN** the selector still lists "April-KR" alongside the ongoing campaigns, so the existing assignment is preserved and re-selectable

#### Scenario: A new order from the overview offers the same campaigns as one from the orders tab

- **GIVEN** the campaigns May-JP (ongoing) and April-KR (closed) are stored
- **WHEN** the user opens a new order from the overview, and separately opens a new order from the orders tab
- **THEN** both editors offer 未歸團 and May-JP once their store has read the campaigns

#### Scenario: A campaign past its closing date is treated as closed when the editor opens

- **GIVEN** the campaign May-JP is stored as ongoing with an automatic closing date of 2026-05-31 and the injected current time is 2026-06-01
- **WHEN** the user opens a new order
- **THEN** May-JP is not offered, because the editor's store evaluates automatic closing against the injected current time when it reads the campaigns

#### Scenario: The form stays usable when the campaigns cannot be read

- **GIVEN** the user edits an order assigned to "April-KR" and the campaigns have never been read because the read failed
- **WHEN** the form opens
- **THEN** the form can be edited and saved, the selector offers only 未歸團 and "April-KR", and the form states that the options could not be read and offers a retry that reads them again

#### Scenario: Merge confirmation form offers ongoing campaigns as toggles

- **WHEN** the user opens the campaign selector inside a merge confirmation form
- **THEN** the selector lists the ongoing campaigns, plus any campaign already carried in from the source orders, as toggleable rows, with no create-campaign action

#### Scenario: Regular orders keep single selection

- **WHEN** the user edits an order that was not produced by a merge and opens the campaign selector
- **THEN** the selector behaves as the existing single-select control with an unassigned option, and choosing the ongoing campaign "May-JP" stores the campaign list ["May-JP"]

#### Scenario: Empty selection means unassigned

- **WHEN** the user deselects every campaign in a merge confirmation form and confirms
- **THEN** the order's campaign list is empty and the trigger row displays 未歸團




---
### Requirement: Renaming a campaign cascades to its orders

The system SHALL replace every occurrence of the old campaign name inside each order's campaign list when a campaign is renamed, and a screen that shows stored orders SHALL show the new name once it has applied the read that follows the write. The renamed campaign and the stored orders SHALL be written in a single save: either both reflect the new name or, when the save fails, both keep the old name and the user is told that the campaign could not be saved. A rename SHALL NOT leave the campaign saved under its new name while its orders still carry the old name.

#### Scenario: Cascade rename

- **WHEN** a campaign named "三月日本團" is renamed to "三月日本團 (補)"
- **THEN** every order whose campaign list previously contained "三月日本團" now contains "三月日本團 (補)" in its place, both in the stored orders and in the order list once it has applied the read that follows the write, with other list elements unchanged

#### Scenario: A failed rename keeps the campaign and its orders on the old name

- **WHEN** a campaign is renamed and the save fails
- **THEN** the stored campaign and every stored order keep the old name, the in-memory orders are not rewritten, and the form stays open and states that the campaign save failed

##### Example: rename with a failing save

- **GIVEN** the campaign 三月日本團 has orders A and B, and saving is made to fail
- **WHEN** the user renames it to 三月日本團 (補) and saves
- **THEN** the stored campaign is still 三月日本團, orders A and B still contain 三月日本團, and the form stays open and shows 開團儲存失敗，請稍後再試。

---
### Requirement: An order can be assigned to multiple campaigns

The system SHALL store an order's campaign assignment as an ordered list of campaign names without duplicates. An order whose campaign list is empty SHALL be treated as unassigned and SHALL NOT belong to any campaign. Multiple campaigns arise only through the merge flow; the regular editor keeps single selection.

#### Scenario: Merge produces a multi-campaign order

- **WHEN** the user confirms a merge whose source orders carry the campaigns "May-JP" and "June-KR"
- **THEN** the merged order records both campaign names in union order

#### Scenario: Unassigned order

- **WHEN** an order has an empty campaign list
- **THEN** the order is excluded from every campaign's distribution and settlement

<!-- @trace
source: add-order-merge
updated: 2026-06-07
code:
  - apps/apple/BuyLedger/Features/Orders/OrdersView.swift
  - apps/apple/BuyLedger/Features/Orders/OrdersCompactView.swift
  - apps/apple/BuyLedger/Features/Orders/OrdersMacView.swift
  - apps/apple/BuyLedgerTests/OrderMergeFeatureTests.swift
  - apps/apple/BuyLedger/Features/Orders/OrdersFeature.swift
  - apps/apple/BuyLedger/Features/Orders/Components/OrderRowView.swift
  - apps/apple/BuyLedger/Features/Orders/Components/OrderMergeCandidateSheet.swift
  - apps/apple/BuyLedger/Features/Orders/OrderMergeFeature.swift
-->
