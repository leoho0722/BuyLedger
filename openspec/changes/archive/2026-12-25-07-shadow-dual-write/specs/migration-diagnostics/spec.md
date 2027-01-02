## Purpose

定義資料遷移狀態在 App 內的呈現方式：設定頁的狀態頁顯示哪些資訊、哪些內容不得顯示、使用者能做什麼。不涵蓋匯入本身的規則 (見 `legacy-store-import`)，也不涵蓋送出裝置的遙測內容 (見 `telemetry-transparency`)。

## ADDED Requirements

### Requirement: The status screen shows the shadow period

The migration status screen SHALL show, once the shadow period has started, its start date, its length in days, the number of shared writes, comparisons, mismatches and lost queues, the time and result of the last comparison, the time and record counts of the last landing when one happened, the name of the cold backup written before that landing when it removed records, and an action that sends a comparison request to the migration engine. Mismatch issues SHALL be listed with their code, entity, record identifiers and field or operation names only.

#### Scenario: Viewing the shadow period

- **GIVEN** a shadow period that started 15 days ago with 40 comparisons, no mismatch and no lost queue
- **WHEN** the user opens the migration status screen
- **THEN** the screen shows the start date, 15 days, 40 comparisons, 0 mismatches and 0 lost queues

#### Scenario: A landing that removed records

- **GIVEN** the last landing removed two records
- **WHEN** the user opens the migration status screen
- **THEN** the screen shows two removed records and the name of the cold backup, and the issue list contains their identifiers

#### Scenario: Running a comparison on demand

- **WHEN** the user taps the compare-now action
- **THEN** a comparison runs and the last comparison time and result update when it finishes

#### Scenario: Tapping compare-now during a comparison

- **GIVEN** a comparison in progress
- **WHEN** the user taps the compare-now action twice
- **THEN** at most one more comparison runs after the current one

### Requirement: Formula reconciliation compares both formula implementations on the device data

The app SHALL reconcile the financial formulas on the device's own data: for every order in one SwiftData snapshot, the order financial results computed by the Swift formulas SHALL be compared with the results computed by the shared formulas through a diagnostic entry of the shared module that takes and returns canonical decimal strings, and the revenue, cost, profit and margin that the dashboard computes SHALL be compared for every calendar month in the device time zone that has an order. The reconciliation SHALL run with every daily comparison and on demand from the status screen. A difference SHALL be recorded as a `formulaMismatch` issue with the order identifier or the month, and the formula result name, without amounts. The status screen SHALL show the number of reconciliations, the number of mismatches and the time of the last reconciliation.

#### Scenario: Reconciling equal results

- **GIVEN** orders in two currencies, a merged order and an order with a percentage fee
- **WHEN** the formula reconciliation runs
- **THEN** every result of every order and of every month with an order is equal on both sides, and the mismatch count stays 0

#### Scenario: A formula result differs

- **GIVEN** a shared formula that rounds the profit of order `A0002` differently
- **WHEN** the formula reconciliation runs
- **THEN** one `formulaMismatch` issue names `A0002` and the profit result, and contains no amount

## MODIFIED Requirements

### Requirement: The settings screen offers a migration status screen

The settings screen SHALL provide a data migration entry as its last row, leading to a status screen that shows the migration state as one of not started, in progress, completed or needs attention, the record count of each entity in the SwiftData store and in the shared database side by side, the completion time when completed, and the list of recorded issues. The screen SHALL show the shared database counts only after a completed import, and SHALL show a placeholder instead of 0 for a count that is not available. When the migration records should exist but cannot be read, including after an unfinished move of the shared database and when the primary store has no file, the screen SHALL show a placeholder instead of stating that no issue was recorded. The screen SHALL take its content from the migration engine and SHALL NOT open the shared database. Every string on the screen SHALL be localized in Traditional Chinese and English.

#### Scenario: After a completed import

- **GIVEN** a completed import of 120 orders
- **WHEN** the user opens the data migration status screen from settings
- **THEN** the state reads completed, the order count reads 120 for both stores, and the completion time is shown

#### Scenario: Before any import

- **WHEN** the status screen is opened on a device where no import has started
- **THEN** the state reads not started and the count and time fields show an empty-state text instead of numbers

#### Scenario: The shared database cannot be read

- **GIVEN** a shared database that cannot be opened
- **WHEN** the status screen is opened
- **THEN** the state reads needs attention, the SwiftData counts are shown with a placeholder for the shared database, and the issue list shows a placeholder

#### Scenario: A move of the shared database did not finish

- **GIVEN** a move of the shared database that stopped after the directory was renamed
- **WHEN** the status screen is opened
- **THEN** the issue list shows a placeholder instead of stating that no issue was recorded

### Requirement: Migration issues are shown without personal content

Each issue on the status screen SHALL show a localized description of its code, the names of the differing fields or the operation when the issue has them, the entity and the identifier or position, and SHALL NOT show customer names, notes, amounts, reference data names or photos.

#### Scenario: A duplicate order identifier issue

- **GIVEN** an issue with the code `duplicateOrderID` for the identifier `A0001`
- **WHEN** the status screen lists the issue
- **THEN** the row shows the localized description, the order entity and `A0001`, and no customer name
