## Purpose

定義共用表現層 Store 的行為規則、給 Swift 的外觀類別與宿主、Store 的壽命、輸入文字與焦點的分界、平台能力的介面、寫入失敗的告知、測試方式，以及 Phase 4 期間 Kotlin Store 與 TCA 共存的方式。不涵蓋 Swift 與 Kotlin 之間的型別互通細節 (見 `swift-export-interop`)、資料變更序號、共用查詢與過期內容的判斷 (見 `shared-ledger-database`)，也不涵蓋畫面的設計系統 (見 `leokit-adoption`)。

## ADDED Requirements

### Requirement: A change from a shared store reloads the matching TCA state

During Phase 4, after a shared store writes ledger data, the TCA side SHALL refresh the order list, the lookup catalog and the root's campaign projection as defined for shared stores and TCA features seeing the same data, and the root SHALL load its campaign projection itself, read-only, once the campaign screens are backed by shared stores. A TCA screen that saves a whole record whose stored content has changed since the screen read it SHALL NOT overwrite the stored content; the save SHALL be reported as a conflict, so that it does not undo the change made by the shared store.

#### Scenario: Renaming a category on a migrated screen

- **WHEN** a category is renamed on the migrated lookup screen while the order list is still a TCA screen
- **THEN** the lookup catalog and the order list refresh, and the order edit form offers the new category name

#### Scenario: Editing an order after a payment method correction

- **GIVEN** the migrated payment method screen has corrected the payment method of 30 orders
- **WHEN** the user then opens one of these orders in the TCA order editor, changes its note and saves
- **THEN** the shared database still holds the corrected payment method of that order, and SwiftData holds the same value after the write-back

#### Scenario: Saving an order before the refresh arrives

- **GIVEN** the migrated lookup screen has renamed the category of an order, and the TCA order list still holds the order with the old category
- **WHEN** the TCA side saves that order with the old content as its base
- **THEN** nothing is written, the save is reported as a conflict, and both databases keep the new category name

### Requirement: A form backed by a shared store closes only after its write has succeeded

A form backed by a shared store SHALL stay open with the user's input until its write has succeeded, and SHALL show the reason when the write fails. When a campaign or lookup form receives a conflict, it SHALL state that the record was updated elsewhere and that this change was not saved, and SHALL let the user load the current content, which discards the input, or close the form; it SHALL NOT offer to overwrite the stored content. When the record no longer exists, the form SHALL state that and SHALL offer only to close.

#### Scenario: A failed write on an open form

- **WHEN** the write of a fee item form fails while the form is open
- **THEN** the form shows the reason and keeps the input

#### Scenario: Loading the current content after a conflict

- **GIVEN** a fee item form whose save returned a conflict because its rate changed elsewhere
- **WHEN** the user loads the current content and saves again after changing the name
- **THEN** the fee item has the new name and the rate that was changed elsewhere

#### Scenario: The record was removed

- **GIVEN** a fee item form whose fee item was removed by another path
- **WHEN** the user saves the form
- **THEN** the form states that the fee item no longer exists and offers only to close

### Requirement: A write that fails after its screen closed is reported to the user

When the user leaves a screen while its write is running and that write then fails, or the ledger is written but the calendar event that belongs to it cannot be removed, the app SHALL show one message that says an action of that screen did not finish and names both possibilities: the change was not saved, or the reminder is still in the calendar. The message SHALL wait until no sheet is presented, several failures that arrive before it is shown SHALL produce one message, and neither the message nor the log SHALL contain names, notes or amounts. A failure that the open screen shows itself SHALL NOT produce this message.

#### Scenario: Leaving a form while the save is running

- **GIVEN** the user has saved a fee item form and closed it before the write finished
- **WHEN** the write fails
- **THEN** the app shows a message that an action of the closed screen did not finish, and the fee item list shows the stored content

#### Scenario: Leaving the campaign detail while its deletion is running

- **GIVEN** the user has confirmed the deletion of a campaign with a reminder and closed its detail before the deletion finished
- **WHEN** the campaign is deleted and the removal of its calendar event fails
- **THEN** the campaign remains deleted and the app shows the message that an action of the closed screen did not finish

#### Scenario: Two late failures while a sheet is open

- **GIVEN** a sheet is presented, and two writes of closed screens fail one after the other
- **WHEN** the user closes the sheet
- **THEN** the app shows one message

### Requirement: Campaigns are closed automatically in one place during coexistence

While the root's campaign projection and the campaign list store both load campaigns, only the campaign list store SHALL evaluate and write the automatic closing of campaigns, at the times that `campaign-management` defines; the root's projection SHALL only read.

#### Scenario: A campaign passes its closing date overnight

- **GIVEN** a campaign whose closing date passed while the app was in the background
- **WHEN** the app returns to the foreground on the next day
- **THEN** the campaign list store closes the campaign once, the closing is written back to SwiftData, and the root's projection shows the closed campaign after its refresh without writing

## MODIFIED Requirements

### Requirement: A shared store and its parent communicate through defined channels

During Phase 4, a TCA parent and a hosted shared store SHALL communicate only through these channels: outputs of the store that the host turns into parent actions; requests of the parent, which it sends once each as an intent through the host of the store and not through the view of the screen, so that they also reach a store whose screen is not visible; data synchronization through the shared change sequence; and environment signals, such as returning to the foreground or a significant time change, which platform interfaces deliver to the store directly. An output that opens another screen SHALL name its destination with a value that shared code defines for both platforms.

#### Scenario: Selecting a customer

- **WHEN** the user taps a customer on the customers screen
- **THEN** the parent receives the selected customer once, and the order list opens with the customer name as its search text

#### Scenario: A parent request is handled once

- **GIVEN** the campaign detail screen covers the campaign list, so the list is not visible
- **WHEN** the user saves the campaign form with a reminder
- **THEN** the store of the campaign list receives the reminder request exactly once, and one calendar reminder exists for the campaign
