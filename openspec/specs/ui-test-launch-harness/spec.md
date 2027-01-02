# ui-test-launch-harness Specification

## Purpose

TBD - created by archiving change 'uitest-foundation'. Update Purpose after archive.

## Requirements

### Requirement: UI test mode activation

The app SHALL enter UI test mode only when a dedicated launch argument is present, and the entire UI test harness SHALL be excluded from release builds through conditional compilation. Activation SHALL happen in the app's launch configurator before a database or the app coordinator is created, so that every object created afterwards receives the overridden values.

#### Scenario: Normal launch is unaffected

- **WHEN** the app launches without the UI test launch argument
- **THEN** it uses the on-disk shared database and the production photo, calendar, and exchange rate objects, opens SwiftData only as `primary-store-switch` "SwiftData is opened only for a pending legacy import" allows, and collects usage records only as `telemetry-transparency` allows

#### Scenario: UI test launch activates the harness

- **WHEN** the app launches with the UI test launch argument
- **THEN** it uses a shared database in the migration directory owned by the UI test store and the UI test doubles for photo, calendar, and exchange rates, initialises no telemetry, and opens SwiftData, in a store owned by the UI test, only when the launch asks for an import from it

#### Scenario: Release build excludes the harness

- **WHEN** the app is built in the release configuration
- **THEN** the UI test harness symbols are absent from the product, and launching it with the UI test launch argument behaves the same as launching it without that argument

---
### Requirement: Deterministic data seeding by profile

The app SHALL accept a seed profile name as a launch argument and SHALL populate the ledger of the launch with the fixed data set that the profile declares: the shared database by default, and the SwiftData store of the UI test when `-BLUITestMigration` is `switched` or `notSwitched`. A launch that passes `newInstallation` SHALL ignore the seed profile, so that the device stays without data, and SHALL log a warning when the profile is not the empty one. A launch whose file-based UI test store already holds the data of a previous launch SHALL keep that data instead of seeding again. Every seeded date SHALL be derived from the injected reference time rather than from the system clock, so the same profile yields structurally identical data on any calendar day. An unknown or absent profile name SHALL be treated as the empty profile. Seeded master data names (order sources, categories, payment methods, reconciliation statuses, fee items) and the master data values that seeded orders reference, including the fee entry names on seeded orders and the fee item and payment method names in seeded order source configurations, SHALL be user data as a user would type it, and SHALL NOT be String Catalog keys.

#### Scenario: Empty profile yields empty states

- **WHEN** the app launches in UI test mode with the empty seed profile
- **THEN** the overview screen shows its onboarding empty state and the orders list shows its no-matching-orders empty state

#### Scenario: Populated profile yields content

- **WHEN** the app launches in UI test mode with a populated seed profile
- **THEN** the orders list shows exactly the number of orders the profile declares, and the overview screen shows content instead of the onboarding empty state

#### Scenario: Populated profile seeds fee configuration

- **WHEN** the app launches in UI test mode with a populated seed profile
- **THEN** the fee item lookup contains fee items, at least one of them applied to new orders, and at least one seeded order source has a fee and accepts at least one payment method with its own fee, so that selecting that order source and payment method in the order editor brings in fees

#### Scenario: Seeded dates follow the injected reference time

- **WHEN** the app launches in UI test mode with a populated seed profile and a given reference time
- **THEN** the order whose profile position is "today" is grouped under the relative today section, and the order whose profile position is "yesterday" is grouped under the relative yesterday section

#### Scenario: Unknown profile falls back to empty

- **WHEN** the app launches in UI test mode with a seed profile name that no profile declares
- **THEN** the ledger is left empty, a warning is logged, and the app continues launching without crashing

#### Scenario: A new installation ignores the profile

- **WHEN** the app launches in UI test mode with a populated seed profile and `-BLUITestMigration newInstallation`
- **THEN** no seed data is written, a warning is logged, and the screens show their empty states

#### Scenario: Seeded master data names are user data

- **GIVEN** any declared seed profile
- **WHEN** the profile is seeded into an in-memory store
- **THEN** no seeded master data name and no order source, category, payment method, reconciliation status or fee entry name referenced by a seeded order or an order source configuration has the dotted shape of a String Catalog key (three or four lowerCamelCase segments, the same format the String Catalog key test enforces)

##### Example: payment method names seeded with master data

| Seeded payment method name | Cardless | Bank transfer |
| --- | --- | --- |
| 信用卡 | no | no |
| 銀行轉帳 | no | yes |
| 無卡 | yes | no |
| 貨到付款 | no | no |
| LINE Pay | no | no |
| Apple Pay | no | no |

A value such as `orders.list.label.cashDelivery` in place of 貨到付款 violates this scenario.

---
### Requirement: Test isolation between launches

Each UI test mode launch SHALL start with the settings declared by its launch arguments and the default value of every other setting. A launch with an in-memory store SHALL also start from a ledger that holds only the seed. A launch with a file-based UI test store SHALL keep the ledger data of the previous launch unless the launch asks to reset the store, to abort the switch or to start as a new installation. The app SHALL NOT read or write the production SwiftData store in UI test mode.

#### Scenario: Data created in one launch does not survive

- **WHEN** a test creates an order in UI test mode with an in-memory store and the app is relaunched with the same launch arguments
- **THEN** the orders list contains only the orders declared by the seed profile, and the created order is absent

#### Scenario: Settings do not leak between launches

- **WHEN** a test switches the app language to English and the app is relaunched without a language launch argument
- **THEN** the app displays its default language

---
### Requirement: Environment injection for time, locale, and identifiers

In UI test mode the app SHALL resolve the current date, calendar and time zone, and the identifiers generated by the Swift code, from injected deterministic values rather than from the system. Identifiers that the shared code generates for new orders, order items and campaigns are random, and UI tests SHALL NOT depend on their values. The reference time SHALL be configurable through a launch argument and SHALL fall back to a fixed default when absent or unparsable.

#### Scenario: Date-dependent grouping is stable

- **WHEN** the same UI test runs on two different calendar days with the same reference time argument
- **THEN** the date section titles, the date range filter results, and the trend chart buckets are identical in both runs

#### Scenario: Unparsable reference time falls back

- **WHEN** the app launches in UI test mode with a reference time argument that is not a valid timestamp
- **THEN** the app uses the fixed default reference time, logs a warning, and continues launching




---
### Requirement: External dependency doubles in UI test mode

In UI test mode the app SHALL replace the photo import, calendar reminder, exchange rate, and local authentication dependencies with doubles that never present system UI and never perform network requests. The photo import double SHALL replace only the handling of the picked items; the add-photos control still opens the system photo picker, because the form presents the picker itself. The calendar double's authorisation outcome SHALL be selectable through a launch argument.

The local authentication double SHALL never present a system biometric prompt, and its outcome SHALL be selectable through a launch argument so that both the success and the failure paths of ledger protection can be exercised. Whether protection starts enabled SHALL likewise be selectable, so that the locked launch state can be reached without first driving the settings screen.

#### Scenario: Photo import does not read the picked items

- **WHEN** photos are picked in UI test mode
- **THEN** one built-in test image per picked item is normalized, staged and attached, and no content of the photo library is read

#### Scenario: Calendar reminder does not prompt for permission

- **WHEN** the user saves a campaign with a reminder in UI test mode
- **THEN** no system permission dialog appears and no event is written to the device calendar

#### Scenario: Calendar authorisation denial is selectable

- **WHEN** the app launches in UI test mode with the calendar denial argument and the user saves a campaign with a reminder
- **THEN** the app shows its permission-denied handling without presenting a system dialog

#### Scenario: Authentication never prompts and its outcome is selectable

- **WHEN** the app launches in UI test mode with an authentication outcome argument and protection is engaged
- **THEN** no system biometric prompt appears and the app follows the selected outcome

#### Scenario: The locked launch state is reachable directly

- **WHEN** the app launches in UI test mode with protection preset to enabled
- **THEN** the app starts in its locked state without the test having to enable protection through the settings screen




---
### Requirement: Load failure injection

The app SHALL accept a launch argument that makes the declared read fail, so that the load failure view and its retry control can be exercised. The failure SHALL be injected where the shared stores read their data, so that the import, the switch and the comparisons read the stores normally and the launch still reaches the root screen. When the argument is absent, reads SHALL succeed normally. When the declared failure delays a read before failing it, whether every read or only the first one fails, the delay duration SHALL be supplied by the launch options as a launch argument and the app SHALL wait at least that duration before failing; the app SHALL NOT keep its own copy of the duration, so that the UI test that sets the duration and the timeouts derived from it share a single source.

#### Scenario: Injected failure surfaces the failure view

- **WHEN** the app launches in UI test mode with the load failure argument for the orders repository
- **THEN** the orders screen shows the load failure view together with its retry control

#### Scenario: Retry after injected failure

- **WHEN** the load failure argument declares that only the first read fails and the user taps retry
- **THEN** the orders screen loads the seeded orders successfully

#### Scenario: The read delay comes from the launch options

- **GIVEN** launch options that declare delayed failing reads for the exchange rates with a delay of 8 seconds
- **WHEN** the app launches in UI test mode and the rates screen starts a read
- **THEN** the read stays loading for at least 8 seconds before it fails, and the test's waiting timeouts are computed from the same 8-second value in the launch options

##### Example: launch arguments for a delayed read

| Launch options | Arguments passed to the app | Delay applied by the app |
| -------------- | --------------------------- | ------------------------ |
| delayed failing orders reads, 8 seconds | `-BLUITestLoadFailure ordersDelayed -BLUITestReadDelaySeconds 8` | at least 8 seconds |
| only the first orders read fails, after 20 seconds | `-BLUITestLoadFailure ordersFirstReadOnly -BLUITestReadDelaySeconds 20` | at least 20 seconds for the first read, none for later reads |
| delayed failing exchange rate reads, 12 seconds | `-BLUITestLoadFailure exchangeRatesDelayed -BLUITestReadDelaySeconds 12` | at least 12 seconds |
| no load failure | no delay argument | none |

#### Scenario: A delayed failure without a valid duration applies no built-in delay

- **GIVEN** a delayed failing read argument with the delay duration argument missing, or with a value that is not a positive whole number of seconds
- **WHEN** the UI test configuration parses the launch arguments
- **THEN** it prints a warning naming the delay argument, and the app applies no delay instead of a built-in duration

#### Scenario: A duration without a delayed failure is ignored

- **GIVEN** the delay duration argument while the load failure argument is absent or names a failure that does not delay
- **WHEN** the UI test configuration parses the launch arguments
- **THEN** it prints a warning that the duration has no delayed failure to apply to, and reads behave as the load failure argument alone declares

#### Scenario: A failing order read does not block the launch

- **WHEN** the app launches in UI test mode with `-BLUITestLoadFailure orders`
- **THEN** the switch is recorded and the root screen appears, and both the order list and the customers screen show the load failure message with a retry control

#### Scenario: Only the first read of the customers screen fails

- **GIVEN** the app was launched in UI test mode with `-BLUITestLoadFailure ordersFirstReadOnly -BLUITestReadDelaySeconds 20`, and the overview started the first order read during the launch
- **WHEN** the user opens the customers screen before that read ends and taps retry after the failure appears
- **THEN** the customers screen first shows the load failure message and then the seeded customers

---
### Requirement: View animations are disabled in UI test mode

In UI test mode the app SHALL disable UIKit view animations during harness activation, before the first scene is created, unless the launch declares the keep-view-animations argument. Neither the app nor the harness SHALL re-enable view animations afterwards in that process, and the harness SHALL NOT offer any other way to re-enable them. Launches without the UI test launch argument SHALL leave view animations untouched. The guarantee covers UIKit view animations only; whether SwiftUI transitions, the keyboard or system presentations also stop is not part of it. The purpose is to keep XCUITest's wait for the app to become idle from stalling after interface changes such as rotation, while UI tests that guard presentation timing races keep the production animation path.

UI tests that verify an alert or a confirmation dialog being presented after a sheet, a confirmation dialog or an alert closes SHALL launch with the keep-view-animations argument, because those races only occur while the closing animation runs.

#### Scenario: UI test launch disables view animations

- **WHEN** the app launches with the UI test launch argument and without the keep-view-animations argument
- **THEN** view animations are disabled once, before the first scene is created, and nothing in the app turns them back on while the process runs

##### Example: UI test launch arguments

| Launch arguments | View animation switch | Notes |
| ---------------- | --------------------- | ----- |
| `-BLUITest` with any seed profile | turned off once | every UI test that does not ask to keep animations |
| `-BLUITest -BLUITestKeepViewAnimations` | not touched | presentation race tests |

#### Scenario: Launch without the UI test argument leaves view animations untouched

- **WHEN** the app launches without the UI test launch argument
- **THEN** the harness does not touch the view animation switch, including when the keep-view-animations argument appears on its own

##### Example: launches outside UI test mode

| Launch arguments | View animation switch | Notes |
| ---------------- | --------------------- | ----- |
| no launch arguments | not touched | normal use of a Debug build |
| `-BLUITestKeepViewAnimations` only | not touched | the argument has no effect outside UI test mode |
| launch from `LaunchPerformanceTests` | not touched | launch timing keeps the production animation path |

#### Scenario: Presentation race tests keep animations

- **WHEN** a UI test verifies that a failure notice appears after a confirmation dialog closes, and that the confirmation can be opened again after the notice closes
- **THEN** the test launches with the keep-view-animations argument, and it fails when the failure notice shares one presentation state with the confirmation dialog

##### Example: deletion failure followed by a second deletion

- **GIVEN** the lookup management screen launched with `-BLUITest`, `-BLUITestLookupWriteFailure` and `-BLUITestKeepViewAnimations`
- **WHEN** the user confirms deleting an item, closes the failure notice, and requests the deletion again
- **THEN** the failure notice appears after the first confirmation closes and the deletion confirmation appears again

<!-- @trace
source: ui-test-disable-view-animations
updated: 2026-11-14
code:
  - apps/ios/BuyLedgerUITests/Support/LaunchOptions.swift
  - apps/ios/BuyLedgerTests/Guards/ViewAnimationSwitchScanTests.swift
  - apps/ios/README.md
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestHarnessViewAnimationTests.swift
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestConfigurationTests.swift
  - apps/ios/BuyLedger/App/Testing/Configuration/BLUITestConfiguration.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestHarness.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignFlowTests.swift
  - apps/ios/BuyLedgerUITests/Tests/More/LookupManagementTests.swift
  - apps/ios/CLAUDE.md
-->

---
### Requirement: UI test launches isolate migration files and use the primary store of the build

In UI test mode, the app SHALL place the shared database, the photo directory, the migration state file, the moved-aside directories and the cold backups in a migration directory owned by the UI test store, and SHALL NOT read or write the production locations of these files. An in-memory UI test store SHALL get a new migration directory on every launch, and resetting a file-based UI test store, or launching it with `notSwitched` or `newInstallation`, SHALL remove its migration directory. With an in-memory UI test store, the cold backup step SHALL be recorded as skipped.

A UI test launch SHALL use the shared database as its primary store before the root screen appears, so that the app runs with the same primary store as the build under test. The launch argument `-BLUITestMigration` SHALL accept `switched`, which SHALL complete the import from the seeded SwiftData store, record the switch and record the legacy store as retired, `notSwitched`, which SHALL use a file-based UI test store and SHALL report no free space, so that the switch is aborted by the same check as on a device and the blocking screen appears, and `newInstallation`, which SHALL start without a SwiftData store, a shared database or a migration state, so that the launch takes the same path as the first launch after an installation. Without the argument, the launch SHALL seed the shared database directly as required by "UI test seeds are written to the shared database".

#### Scenario: Seeded orders appear with the shared database as primary

- **WHEN** a UI test launches with the default seed profile and without a migration launch argument
- **THEN** the seeded orders appear in the order list, and the shared database in the migration directory contains them

#### Scenario: A test that needs an aborted switch

- **WHEN** a UI test launches with `-BLUITestMigration notSwitched`
- **THEN** the blocking screen states that the data migration has not finished because of missing free space, no ledger screen exists, and its entry opens the migration status screen

#### Scenario: A test that needs a new installation

- **WHEN** a UI test launches with `-BLUITestMigration newInstallation` and the argument for the consent page, and answers the page
- **THEN** the page appears first, the order list is empty afterwards, and the settings page has no entry to the migration status screen

#### Scenario: Migration files do not survive a relaunch

- **GIVEN** a UI test launch with an in-memory store that recorded the switch and saved an order that is not part of the seed
- **WHEN** the app is relaunched in UI test mode with the same seed profile
- **THEN** the order list shows the seeded orders without the saved one

---
### Requirement: UI test seeds are written to the shared database

A UI test launch without the `-BLUITestMigration` argument SHALL write its seed data directly to the shared database through a debug-only entry of the shared code, using seed definitions kept in shared code, and SHALL record the device as switched without opening SwiftData. A launch that passes `-BLUITestMigration` with `switched` or `notSwitched` SHALL seed SwiftData and run the import or switch that the argument names, and with `newInstallation` it SHALL write no seed data. For every seed profile, both ways SHALL produce the same content in the shared database.

#### Scenario: A default UI test launch

- **WHEN** a UI test launches the app with a seed profile and without `-BLUITestMigration`
- **THEN** the seed data is written to the shared database, no SwiftData store is opened, and the screens show the profile's data

#### Scenario: A migration scenario

- **WHEN** a UI test launches the app with `-BLUITestMigration switched`
- **THEN** the seed data is written to SwiftData, and the import and the switch complete before the root screen appears

#### Scenario: One profile seeded both ways

- **WHEN** the same seed profile is written directly in one launch and imported from SwiftData in another
- **THEN** the shared databases of both launches have the same content checksum

---
### Requirement: UI test launches do not use the backend

In UI test mode the app SHALL replace the backend client, the source of App Check tokens, the issued credential and the model menu with doubles that stay in the memory of the process. A UI test launch SHALL NOT send a request to App Check, to the backend or to the AI provider. The doubles SHALL provide a fixed credential that is an obvious placeholder and the menu with the models `claude-haiku-5-5`, `claude-sonnet-5-6` and `claude-opus-5-6`, whose default model is `claude-sonnet-5-6`. A launch argument SHALL select the case in which no menu has ever been received.

#### Scenario: Opening the AI summary in a UI test

- **WHEN** the app launches in UI test mode and the test opens the AI summary sheet
- **THEN** the sheet shows the summary of the test double, and no network request is sent

#### Scenario: The menu is unavailable

- **WHEN** the app launches in UI test mode with the argument for a menu that has never been received and the test opens the settings page
- **THEN** the AI summary section shows the model in use and the unavailable state with a retry action

---
### Requirement: UI test launches keep the user's own key in memory

In UI test mode the app SHALL replace the storage of the user's own AI summary key with a double that stays in the memory of the process and starts without a key. A launch argument SHALL let the double start with a key that is an obvious placeholder. A UI test launch SHALL NOT create, read, change or delete a synchronizable Keychain item, because such an item is shared with every device of the same Apple Account.

#### Scenario: Saving a key in a UI test

- **GIVEN** the app was used outside UI test mode and the user's own key is stored as a synchronizable Keychain item
- **WHEN** a UI test launch saves a key on the settings page, clears it and ends
- **THEN** the synchronizable Keychain item has the same content and modification date as before

#### Scenario: Starting with a saved key

- **WHEN** the app launches in UI test mode with the argument for a saved key and the test opens the settings page
- **THEN** the AI summary section states that the user's own key is in use

---
### Requirement: UI test launches skip the consent page unless a test asks for it

A UI test launch SHALL start with a stored choice of not collecting records, so that the main content appears directly and no record leaves the device. A launch argument SHALL let a test start without a stored choice, so that the page asking for consent appears. A relaunch that keeps the data SHALL keep the choice made on that page.

#### Scenario: A default UI test launch goes straight to the main content

- **WHEN** a UI test launches the app without the argument for the page
- **THEN** the main content appears, and the control in settings shows that collection is off

#### Scenario: A test that needs the page

- **WHEN** a UI test launches the app with the argument for the page
- **THEN** the page is shown before the main content

---
### Requirement: A UI test can read the address of a web page the app opens

A launch argument SHALL make the app show the address of a web page it would open, in an alert, instead of handing the address to the browser. A UI test launch without the argument SHALL hand the address to the browser as a normal launch does.

#### Scenario: Reading the address of an opened web page

- **WHEN** a UI test launches the app with the argument for showing opened addresses and taps a link to a web page
- **THEN** an alert shows the complete address, and the browser does not open

#### Scenario: A UI test launch without the argument opens the browser

- **WHEN** a UI test launches the app without that argument and taps a link to a web page
- **THEN** the browser opens
