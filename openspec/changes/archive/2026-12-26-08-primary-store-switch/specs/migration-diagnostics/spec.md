## Purpose

定義資料遷移狀態在 App 內的呈現方式：設定頁的狀態頁顯示哪些資訊、哪些內容不得顯示、使用者能做什麼。不涵蓋匯入本身的規則 (見 `legacy-store-import`)，也不涵蓋送出裝置的遙測內容 (見 `telemetry-transparency`)。

## ADDED Requirements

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
