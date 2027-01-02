## Purpose

定義資料遷移狀態在 App 內的呈現方式：設定頁的狀態頁顯示哪些資訊、哪些內容不得顯示、使用者能做什麼。不涵蓋匯入本身的規則 (見 `legacy-store-import`)，也不涵蓋送出裝置的遙測內容 (見 `telemetry-transparency`)。

## MODIFIED Requirements

### Requirement: The settings screen offers a migration status screen

When the legacy data state reported to the shared presentation layer is not absent, the settings screen SHALL provide a data migration entry as its last row, leading to a status screen that shows the migration state as one of not started, in progress, completed or needs attention, the record count of each entity in the SwiftData store and in the shared database at the time of the import side by side, the completion time when completed, the switch time once the shared database became the primary store, the retirement time of the legacy store and the recorded date up to which it holds data, the number of moved-aside shared database directories and the time of each, and the list of recorded issues. The counts of both stores after a completed import SHALL be the counts that the import recorded, because the import completes only when both stores are equal and SwiftData is not opened after the switch. The moved-aside directories SHALL NOT be listed when there are none, and their paths SHALL NOT be shown. The screen SHALL show the shared database counts only after a completed import, and SHALL show a placeholder instead of 0 for a count that is not available. A ledger that was started empty has no import, so the screen SHALL state that no legacy data was imported and SHALL NOT show the counts. The screen SHALL first state whether the data can be used normally; when the state is needs attention it SHALL show the same reason as the blocking screen instead, and while the shared database cannot be read it SHALL NOT state that the data can be used. When the migration records should exist but cannot be read, including after an unfinished move of the shared database, the screen SHALL show a placeholder instead of stating that no issue was recorded. The screen SHALL take its content from the migration engine, SHALL NOT open the SwiftData store, and SHALL open the shared database only through the migration engine. When the legacy data state is absent, the settings screen SHALL NOT show the entry. The screen SHALL NOT show shadow period statistics, the primary store or a rollback path, and SHALL NOT offer a comparison action. Every string on the screen SHALL be localized in Traditional Chinese and English.

#### Scenario: After a completed import

- **GIVEN** a completed import of 120 orders
- **WHEN** the user opens the data migration status screen from settings
- **THEN** the state reads completed, the order count reads 120 for both stores, and the completion time is shown

#### Scenario: A legacy store waiting for import

- **GIVEN** a legacy store exists and no import has started
- **WHEN** the status screen is opened
- **THEN** the state reads not started and the count and time fields show an empty-state text instead of numbers

#### Scenario: The shared database cannot be read before the switch

- **GIVEN** a legacy store that is waiting for import and a shared database that cannot be opened
- **WHEN** the status screen is opened from the blocking screen
- **THEN** the state reads needs attention, the SwiftData counts are shown with a placeholder for the shared database, and the issue list shows a placeholder

#### Scenario: A move of the shared database did not finish

- **GIVEN** a move of the shared database that stopped after the directory was renamed
- **WHEN** the status screen is opened
- **THEN** the issue list shows a placeholder instead of stating that no issue was recorded

#### Scenario: After the retirement

- **GIVEN** a device whose switch and legacy store retirement are recorded
- **WHEN** the user opens the data migration status screen
- **THEN** the switch time, the retirement time and the date up to which the legacy store holds data are shown, the counts are those of the import, and no shadow period section, primary store, rollback path or compare-now action appears

#### Scenario: A ledger that was started empty

- **GIVEN** a device whose legacy store is retired and whose ledger was started empty
- **WHEN** the user opens the data migration status screen
- **THEN** the state reads completed, the screen states that the ledger was started empty and that no legacy data was imported, and no record counts are shown

#### Scenario: A new installation

- **GIVEN** a device whose legacy data state is absent
- **WHEN** the user opens the settings screen
- **THEN** no data migration entry is shown

### Requirement: The user can start a new check after automatic retries stop

When the state is needs attention, the status screen SHALL offer a re-check action that sends a re-check request to the migration engine. While a blocking screen is shown, the re-check SHALL be the retry defined by `primary-store-switch`: it SHALL check the import preconditions and, when they hold, SHALL run one new import although automatic attempts have stopped. It SHALL NOT reset the consecutive failure count: a failed attempt SHALL add to that count, and a completed import SHALL reset it. After the normal interface has appeared, a re-check SHALL only read the content of the status screen again. The status screen SHALL show the in-progress state while it runs, SHALL hold no migration rule of its own, and SHALL read its state only from the migration engine.

#### Scenario: Re-checking after three failures

- **GIVEN** automatic retries stopped after three failures
- **WHEN** the user taps the re-check action
- **THEN** the state changes to in progress and a new import attempt starts

#### Scenario: Tapping re-check repeatedly

- **GIVEN** a re-check in progress
- **WHEN** the user taps the re-check action again
- **THEN** no second import runs at the same time

#### Scenario: Re-checking from the blocking screen

- **GIVEN** the blocking screen after three failed imports, and the migration status screen opened from it
- **WHEN** the user taps the re-check action
- **THEN** the retry runs once and the failure count is not reset before it has ended

## REMOVED Requirements

### Requirement: The status screen shows the shadow period

**Reason**: The shadow period statistics and the daily comparison are removed when the write-back stops.

**Migration**: The status screen keeps the import results, the switch time and the issue list, as stated in "The settings screen offers a migration status screen".

### Requirement: The status screen shows the primary store and the rollback path

**Reason**: After the write-back stops, the shared database is the only primary store and no build can take over with current data, so there is no rollback path to show.

**Migration**: The status screen shows the switch time and the retirement time instead, as stated in "The settings screen offers a migration status screen"; the fallback during TestFlight is described in the iOS README.

### Requirement: Formula reconciliation compares both formula implementations on the device data

**Reason**: The reconciliation compared the Swift and Kotlin formulas on device data while both were in use; after the write-back stops only the shared formulas compute what the screens show.

**Migration**: Formula agreement stays covered by the shared fixtures of `financial-formula-parity`.
