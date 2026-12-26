## Purpose

定義共用表現層 Store 的行為規則、給 Swift 的外觀類別與宿主、Store 的壽命、輸入文字與焦點的分界、平台能力的介面、寫入失敗的告知、測試方式，以及導覽與啟動畫面的歸屬。不涵蓋 Swift 與 Kotlin 之間的型別互通細節 (見 `swift-export-interop`)、資料變更序號、共用查詢與過期內容的判斷 (見 `shared-ledger-database`)，也不涵蓋畫面的設計系統 (見 `leokit-adoption`)。

## ADDED Requirements

### Requirement: The platform coordinators own navigation and launch presentation

On iOS, each window SHALL have its own observable app coordinator that owns the selected tab and one coordinator per tab, and one app session per process SHALL own the single session store, which covers the launch, the app lock and a database that cannot be opened, and SHALL be shared by every window; opening another window SHALL NOT run the launch preparation again and SHALL NOT ask for another authentication. Each app coordinator SHALL present the phase of the shared session, and each tab coordinator SHALL own the navigation path and the presentation queue of its tab and the store handles of the elements it presents. Shared stores SHALL express navigation only as outputs that name a destination from a destination vocabulary declared in shared code, and the coordinators SHALL decide how to present it; the only exception is the AI summary, which the order list asks for with an output that carries the prepared prompt, provider and model, because it is a sheet over the same tab and its content does not belong in the vocabulary. Selecting a row of a list whose selection the platform shows, such as the order list, SHALL go to the coordinator directly and SHALL use the same function as every other source of that destination. The session store SHALL map the result of a platform launch preparation capability, which reports a platform-neutral legacy data state of absent, pending import or imported, to the launch phase; the settings screen SHALL offer the data migration entry only when the legacy data state is not absent. Accessibility identifiers used by UI tests SHALL stay unchanged.

#### Scenario: Opening an order from the list

- **WHEN** the user taps an order in the order list
- **THEN** the orders coordinator shows the detail of that order through the function that it also uses for an order opened from another tab

#### Scenario: Opening the settings from the order list

- **GIVEN** the AI summary is turned off, and another tool is open in the More tab
- **WHEN** the user asks for a summary and chooses to go to the settings
- **THEN** the store emits the settings destination, and the app coordinator shows the settings screen in the More tab through the operation that every destination uses

#### Scenario: Launching with app lock enabled

- **GIVEN** app lock is enabled
- **WHEN** the app launches
- **THEN** the session store reports that the content is locked and the app coordinator shows the app lock screen before the normal interface

#### Scenario: A second window opens after launch

- **WHEN** a second window opens while the first window shows the normal interface
- **THEN** the second window shows the normal interface without running the launch preparation again and without another authentication

#### Scenario: One unlock serves every window

- **WHEN** the app returns to the foreground with two windows while the app lock is on, and the user authenticates once
- **THEN** both windows return to the normal interface

#### Scenario: A platform without legacy data

- **WHEN** the launch preparation reports that legacy data is absent
- **THEN** the session store goes to the normal interface without a preparing phase, and the settings screen shows no data migration entry

#### Scenario: Two windows on iPad

- **WHEN** the user opens the order edit form in two windows
- **THEN** each window's coordinators hold their own edit store, and closing one form closes only that store

### Requirement: A resident tab does not recalculate while it is off screen

The stores of the overview, the order list, the campaign list and the analytics stay open while the user is on another tab. The platform coordinator SHALL tell each of them when its tab goes on or off screen. While its tab is off screen, a store that already shows content SHALL keep receiving the ledger, the lookups, the settings and the environment events, and SHALL NOT recalculate the content; when the tab comes back it SHALL recalculate once from the latest data and the current time if anything was received in the meantime, and SHALL NOT recalculate otherwise. The appearance of the screen SHALL count as the tab being on screen. A store that has no calculated content yet SHALL calculate it even when its tab is off screen, and a ledger without orders SHALL change the overview and the analytics at once. When the user goes to the orders tab to see the orders of one customer or one category while its list still has to recalculate, the order list SHALL apply the filter to the latest orders before the platform coordinator decides whether the open order detail is still listed. Work that does not only serve the screen SHALL continue while the tab is off screen: writes, calendar reminders, the automatic close of campaigns, and the number of orders in progress that the badge of the orders tab shows.

#### Scenario: An order changes while another tab is on screen

- **GIVEN** the overview, the order list, the campaign list and the analytics have shown their content, and the orders tab is on screen
- **WHEN** the user saves an order
- **THEN** the order list shows the change, and the overview, the campaign list and the analytics keep their content without a calculation

#### Scenario: The tab returns after a change

- **GIVEN** two orders were added while the overview was off screen
- **WHEN** the user goes back to the overview
- **THEN** the overview calculates once and shows figures that include both orders

#### Scenario: The tab returns without a change

- **WHEN** the user leaves the overview and comes back before anything changed
- **THEN** going back does not start a calculation by itself; only the appearance of the screen refreshes the figures with the current time

#### Scenario: The orders of a customer are opened after a change

- **GIVEN** the detail of an order is open on the orders tab, and while another tab was on screen that order was given to a customer
- **WHEN** the user opens the orders of that customer from another tab
- **THEN** the list shows the order and its detail stays open

#### Scenario: The first content is computed off screen

- **GIVEN** the app just opened on the overview
- **WHEN** the ledger is read for the first time
- **THEN** the order list, the campaign list and the analytics calculate their content although their tabs are off screen, so the first switch to them shows content

#### Scenario: The order count badge follows a change

- **GIVEN** the badge of the orders tab shows 1 and the overview is off screen
- **WHEN** a second order in progress is saved
- **THEN** the badge shows 2, and the overview does not calculate

#### Scenario: Campaigns close automatically while the tab is off screen

- **GIVEN** the campaigns tab is off screen and a campaign that is still open has a close date of yesterday
- **WHEN** the app returns to the foreground
- **THEN** the campaign is closed, and the campaign list calculates only when its tab comes back

### Requirement: A form brings the reason of a failed save into view

When a form that is still open shows a new reason why its save did not finish, the form SHALL scroll until the reason is on screen and SHALL announce it to assistive technology in the language chosen in the app. This applies to every text size the app supports. A form SHALL NOT scroll when the reason disappears or stays the same.

#### Scenario: The save of a campaign form fails at a large text size

- **GIVEN** a new campaign form at an accessibility text size, where the place of the reason is below the visible area
- **WHEN** the save fails
- **THEN** the form scrolls and the reason is on screen

#### Scenario: The save of a lookup form fails at a large text size

- **GIVEN** a fee item form at an accessibility text size, where the place of the reason is below the visible area
- **WHEN** the save fails
- **THEN** the form scrolls and the reason is on screen

## MODIFIED Requirements

### Requirement: A shared store and its parent communicate through defined channels

A shared store and the element that presents it SHALL communicate only through these channels: outputs of the store that the presenting element turns into navigation or into the actions of its parent; arguments given to the factory that creates the store; requests that the coordinator which owns the store sends once each as an intent through the host of the store, so that they also reach a store whose screen is not visible; data that the store observes through the shared queries; and environment signals, such as returning to the foreground or a significant time change, that platform capabilities deliver to the store directly. After an element was removed from a navigation path or a presentation, the coordinator that owned it SHALL take the remaining outputs of its store, SHALL close the store once, and SHALL then handle those outputs.

#### Scenario: Selecting a customer

- **WHEN** the user taps a customer on the customers screen backed by a shared store
- **THEN** the store emits the selected customer output, the presenting element turns it into navigation to the order list, and the order list opens with the customer name as its search text

#### Scenario: A parent request is handled once

- **GIVEN** the campaign detail screen covers the campaign list, so the list is not visible
- **WHEN** the user saves the campaign form with a reminder
- **THEN** the store of the campaign list receives the reminder request exactly once, and one calendar reminder exists for the campaign

#### Scenario: Leaving a screen that still has an output

- **GIVEN** a pushed screen whose store has emitted an output that was not taken yet
- **WHEN** the user leaves the screen with the system back gesture
- **THEN** the coordinator handles the output once, and the store is closed once

### Requirement: A shared store covers one screen

Each shared store SHALL correspond to one screen. Logic without a screen of its own, such as loading, SHALL belong to the store of the screen that shows its result. Navigation paths and presented items SHALL be owned by the platform coordinators, and a store SHALL NOT exist only to hold presentation or navigation state. A shared store that needs an argument, such as an order identifier, SHALL receive it when it is created.

#### Scenario: Loading belongs to the screen

- **WHEN** the shared store of a screen that loads its data is inspected
- **THEN** the loading logic is part of that store, and no separate loading store exists

### Requirement: User preferences keep their keys and formats

The preference rules (key names, default values, the stored form of a model that equals the provider default, and the handling of a missing provider) SHALL be implemented once in shared code over a key-value platform storage. The iOS storage SHALL read and write the same seven user defaults keys with the same value formats as the existing settings service, so that a build from before the migration reads preferences written after it. The case table recorded from the settings service of the earlier builds SHALL be verified against the shared rules. The monthly profit goal SHALL round-trip between the shared decimal value and the stored value without change for `0`, `12345.67` and `10000000`. A preference written on one screen SHALL reach the other screens that read it without a relaunch.

#### Scenario: Changing the default currency

- **WHEN** the user changes the default currency on the migrated settings screen
- **THEN** the stored user defaults value equals the value the previous settings screen would have written

#### Scenario: Changing the monthly goal on the settings screen

- **GIVEN** the dashboard shows the monthly profit goal
- **WHEN** the user changes the goal on the settings screen
- **THEN** the dashboard shows the new goal without a relaunch

## REMOVED Requirements

### Requirement: Shared stores and TCA features see the same data

**Reason**: After Phase 4 no TCA feature remains, so there is no TCA state to keep in step with the shared stores.
**Migration**: Shared stores observe the shared queries directly; no reload of TCA state is needed.

### Requirement: A change from a shared store reloads the matching TCA state

**Reason**: After Phase 4 no TCA root exists to reload.
**Migration**: Shared stores observe the shared queries directly.

### Requirement: Campaigns are closed automatically in one place during coexistence

**Reason**: After Phase 4 the root's campaign projection is removed, so the campaign list store is the only loader of campaigns.
**Migration**: The campaign list store keeps closing campaigns at the times that `campaign-management` defines.
