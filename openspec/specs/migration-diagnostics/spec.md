# migration-diagnostics Specification

## Purpose

定義資料遷移狀態在 App 內的呈現方式：設定頁的狀態頁顯示哪些資訊、哪些內容不得顯示、使用者能做什麼。不涵蓋匯入本身的規則 (見 `legacy-store-import`)，也不涵蓋送出裝置的遙測內容 (見 `telemetry-transparency`)。

## Requirements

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

---
### Requirement: Migration issues are shown without personal content

Each issue on the status screen SHALL show a localized description of its code, the names of the differing fields or the operation when the issue has them, the entity and the identifier or position, and SHALL NOT show customer names, notes, amounts, reference data names or photos.

#### Scenario: A duplicate order identifier issue

- **GIVEN** an issue with the code `duplicateOrderID` for the identifier `A0001`
- **WHEN** the status screen lists the issue
- **THEN** the row shows the localized description, the order entity and `A0001`, and no customer name

---
### Requirement: The user can start a new check after automatic retries stop

When the state is needs attention, the status screen SHALL offer a re-check action that sends a re-check request to the migration engine. The re-check SHALL reset the consecutive failure count, run the import preconditions and, when they hold, a new import. While a blocking screen is shown, the re-check SHALL instead be the retry defined by `primary-store-switch`, which keeps the counts until it has ended, and the compare action SHALL be disabled. The status screen SHALL show the in-progress state while it runs, SHALL hold no migration rule of its own, and SHALL read its state only from the migration engine.

#### Scenario: Re-checking after three failures

- **GIVEN** automatic retries stopped after three failures
- **WHEN** the user taps the re-check action
- **THEN** the state changes to in progress and a new import attempt starts

#### Scenario: Tapping re-check repeatedly

- **GIVEN** a re-check in progress
- **WHEN** the user taps the re-check action again
- **THEN** no second import runs at the same time

#### Scenario: Re-checking from the blocking screen

- **GIVEN** the blocking screen of a build whose constant selects the shared database, after three failed imports, and the migration status screen opened from it
- **WHEN** the user taps the re-check action
- **THEN** the retry runs once, the failure count is not reset before it has ended, and the compare action is disabled

---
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

---
### Requirement: Formula reconciliation compares both formula implementations on the device data

The app SHALL reconcile the financial formulas on the device's own data as long as both implementations exist: for every order in one SwiftData snapshot, the order financial results computed by the Swift formulas SHALL be compared with the results computed by the shared formulas through a diagnostic entry of the shared module that takes and returns canonical decimal strings. The monthly revenue, cost, profit and margin of the dashboard SHALL NOT be reconciled any more, because the shared formulas are their only implementation once the dashboard is backed by the shared store. The reconciliation SHALL run with every daily comparison and on demand from the status screen. A difference SHALL be recorded as a `formulaMismatch` issue with the order identifier and the formula result name, without amounts. The status screen SHALL show the number of reconciliations, the number of mismatches and the time of the last reconciliation.

#### Scenario: Reconciling equal results

- **GIVEN** orders in two currencies, a merged order and an order with a percentage fee
- **WHEN** the formula reconciliation runs
- **THEN** every result of every order is equal on both sides, and the mismatch count stays 0

#### Scenario: A formula result differs

- **GIVEN** a shared formula that rounds the profit of order `A0002` differently
- **WHEN** the formula reconciliation runs
- **THEN** one `formulaMismatch` issue names `A0002` and the profit result, and contains no amount

---
### Requirement: The status screen shows the primary store and the rollback path

The migration status screen SHALL show which store is primary, the switch time once a switch is recorded, the state of the write-back as active, stopped or unavailable, the time and record counts of the last alignment, the name of the cold backup written before that alignment when it removed records, the identifiers of orders whose photo files could be restored from neither store, and whether a rollback to the 2.7.0 build is currently available, stating that no older build can be used. A rollback SHALL be shown as unavailable when the SwiftData store cannot be opened or the write-back is stopped after a failed alignment, with a localized explanation. When an order has a photo that neither store can provide, the rollback SHALL still be shown as available, with a note that the previous build will ask before it continues without that photo. After an aborted switch, the screen SHALL show SwiftData as the primary store, the needs attention state and the recheck action.

#### Scenario: After a clean switch

- **GIVEN** a switch recorded at 09:30 and no alignment
- **WHEN** the user opens the migration status screen
- **THEN** the screen shows the shared database as primary, the switch time 09:30, an active write-back and an available rollback

#### Scenario: An alignment removed a record

- **GIVEN** the last alignment removed one SwiftData order that the shared database did not have
- **WHEN** the user opens the migration status screen
- **THEN** the screen shows one removed record and the name of the cold backup, and the issue list contains the order identifier

#### Scenario: A photo is missing from both stores

- **GIVEN** the switch is recorded and neither store can provide a photo of order `A0005`
- **WHEN** the user opens the migration status screen
- **THEN** the screen names `A0005`, and the rollback reads available with the note about the missing photo

#### Scenario: An aborted switch

- **GIVEN** a switch that was aborted because the stores still differ
- **WHEN** the user opens the migration status screen
- **THEN** the screen shows SwiftData as primary, the needs attention state and the recheck action

#### Scenario: SwiftData cannot be opened after the switch

- **GIVEN** the switch is recorded and the SwiftData store fails to open
- **WHEN** the user opens the migration status screen
- **THEN** the write-back reads unavailable and the rollback reads unavailable with its explanation
