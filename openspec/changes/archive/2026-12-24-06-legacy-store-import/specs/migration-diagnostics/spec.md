## Purpose

定義資料遷移狀態在 App 內的呈現方式：設定頁的狀態頁顯示哪些資訊、哪些內容不得顯示、使用者能做什麼。不涵蓋匯入本身的規則 (見 `legacy-store-import`)，也不涵蓋送出裝置的遙測內容 (見 `telemetry-transparency`)。

## ADDED Requirements

### Requirement: The settings screen offers a migration status screen

The settings screen SHALL provide a data migration entry as its last row, leading to a status screen that shows the migration state as one of not started, in progress, completed or needs attention, the record count of each entity in the SwiftData store and in the shared database side by side, the completion time when completed, and the list of recorded issues. The screen SHALL show the shared database counts only after a completed import, and SHALL show a placeholder instead of 0 for a count that is not available. When the migration records should exist but cannot be read, the screen SHALL show a placeholder instead of stating that no issue was recorded. Every string on the screen SHALL be localized in Traditional Chinese and English.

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

### Requirement: Migration issues are shown without personal content

Each issue on the status screen SHALL show a localized description of its code, the entity and the identifier or position, and SHALL NOT show customer names, notes, amounts, reference data names or photos.

#### Scenario: A duplicate order identifier issue

- **GIVEN** an issue with the code `duplicateOrderID` for the identifier `A0001`
- **WHEN** the status screen lists the issue
- **THEN** the row shows the localized description, the order entity and `A0001`, and no customer name

### Requirement: The user can start a new check after automatic retries stop

When the state is needs attention, the status screen SHALL offer a re-check action that sends a re-check request to the migration engine. The re-check SHALL reset the consecutive failure count, run the import preconditions and, when they hold, a new import. The status screen SHALL show the in-progress state while it runs, SHALL hold no migration rule of its own, and SHALL read its state only from the migration engine.

#### Scenario: Re-checking after three failures

- **GIVEN** automatic retries stopped after three failures
- **WHEN** the user taps the re-check action
- **THEN** the state changes to in progress and a new import attempt starts

#### Scenario: Tapping re-check repeatedly

- **GIVEN** a re-check in progress
- **WHEN** the user taps the re-check action again
- **THEN** no second import runs at the same time
