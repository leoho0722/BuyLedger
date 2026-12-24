## Purpose

定義 iOS App 把 SwiftData V19 的資料匯入共用帳本資料庫的規則：前提檢查、冷備份、異常處置、以快照為準的完成判定與重跑，以及之後遷移階段共用的主要來源標記、單一清空入口與遷移引擎。不涵蓋匯入之後兩邊同時寫入的規則 (見 `shadow-dual-write`)，也不涵蓋狀態頁與遠端摘要的呈現 (見 `migration-diagnostics`)。

## MODIFIED Requirements

### Requirement: An interrupted import starts over and stops retrying after repeated failures

While the migration state records SwiftData as the primary store, when the shared database has no import completion marker, the app SHALL clear the ledger tables through the single clearing entry point when importing again, after every record and photo of SwiftData has been read and right before the new records are written, SHALL keep the existing photo files, the migration metadata and the migration issues, and SHALL reuse photo files whose hash is already present. A checksum mismatch, an aborting anomaly or an import error SHALL count as a failure in the migration metadata, and an attempt interrupted by process termination SHALL NOT count. After three consecutive failures, the app SHALL stop retrying automatically until the user starts a new check from the migration status screen, which resets the count.

The app SHALL record the start of every attempt in the migration state before the attempt begins and SHALL clear that record when the attempt ends with any result. When the start cannot be recorded, the attempt SHALL NOT begin. After five consecutive attempts that started and did not end, the app SHALL stop retrying automatically until the user starts a new check from the migration status screen, which resets this count as well. This count SHALL be separate from the failure count, and rebuilds and comparisons of the shadow period SHALL use the same count.

While the migration state records the shared database as the primary store, the app SHALL NOT clear the shared database or import into it because a completion marker is missing, and SHALL treat such a database as unavailable as defined by `primary-store-switch`.

#### Scenario: The app is terminated during the import

- **GIVEN** the app was terminated after the photo files were written and before the completion marker
- **WHEN** the app launches again
- **THEN** the ledger tables are cleared, the existing photo files are reused without being rewritten, a new import runs to completion, and the failure count is unchanged

#### Scenario: Three failures in a row

- **GIVEN** three consecutive attempts ended with a failure
- **WHEN** the app launches
- **THEN** no import starts until the user taps the re-check action

#### Scenario: Repeated interruptions stop automatic retries

- **GIVEN** five consecutive attempts started and were terminated before they ended
- **WHEN** the app launches
- **THEN** no import starts, the state is needs attention, and a re-check runs one import and resets the count when it ends

#### Scenario: The failure count survives clearing the ledger

- **GIVEN** two consecutive failures were recorded
- **WHEN** the ledger tables are cleared before the next attempt
- **THEN** the recorded failure count is still 2

#### Scenario: A missing completion marker after the switch

- **GIVEN** the migration state records the shared database as the primary store and the import completion marker is missing
- **WHEN** the app launches
- **THEN** no ledger row is cleared, no import starts, no SwiftData record is changed, and the blocking screen for the shared database is shown

### Requirement: The import starts only when its preconditions hold

The import SHALL start only when all of the following hold: the SwiftData bootstrap state is healthy; the migration state records SwiftData as the primary store and no unfinished move of the shared database; the available capacity for important usage is at least twice the combined size of the store file and its write-ahead log; a cold backup has been written and verified; the shared database has no import completion marker or has a pending rebuild; and it is not the case that SwiftData has no order while the shared database has orders, unless the user chose to continue empty. In a build whose constant selects SwiftData, the import SHALL be requested from the migration engine after the root screen appears, SHALL run in the background, and SHALL NOT block any screen. In a build whose constant selects the shared database, the switch procedure of `primary-store-switch` SHALL run the import while the preparing screen is shown, and after that the import SHALL run only when the user requests a recheck. The shared database file SHALL be created only after the preconditions hold. Whether the SwiftData data changed after a completed import SHALL NOT start a new import.

#### Scenario: The store failed to open

- **GIVEN** the SwiftData bootstrap state is degraded
- **WHEN** the app launches
- **THEN** no import starts and the shared database is not created

#### Scenario: Not enough free space

- **GIVEN** the store and its log occupy 300 MB and 500 MB are available
- **WHEN** the import preconditions are checked
- **THEN** the import does not start and the status records insufficient space

#### Scenario: An import already completed

- **GIVEN** the shared database has an import completion marker and orders were added to SwiftData afterwards
- **WHEN** the app launches
- **THEN** no import starts

#### Scenario: The migration state records the shared database as primary

- **GIVEN** the migration state records the shared database as the primary store
- **WHEN** a build that uses SwiftData as its primary store launches
- **THEN** no import starts and the migration state is not rewritten to SwiftData by the import

#### Scenario: A rebuild was interrupted before it started

- **GIVEN** the shared database has an import completion marker and a pending rebuild
- **WHEN** the app launches
- **THEN** the import runs again from SwiftData

#### Scenario: SwiftData is empty and the shared database is not

- **GIVEN** SwiftData has no order, and the shared database has 12 orders and no import completion marker
- **WHEN** an import is requested
- **THEN** the import does not start and the shared database still has 12 orders
