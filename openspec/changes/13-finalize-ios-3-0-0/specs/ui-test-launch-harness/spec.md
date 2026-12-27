## ADDED Requirements

### Requirement: UI test launches keep the user's own key in memory

In UI test mode the app SHALL replace the storage of the user's own AI summary key with a double that stays in the memory of the process and starts without a key. A launch argument SHALL let the double start with a key that is an obvious placeholder. A UI test launch SHALL NOT create, read, change or delete a synchronizable Keychain item, because such an item is shared with every device of the same Apple Account.

#### Scenario: Saving a key in a UI test

- **GIVEN** the app was used outside UI test mode and the user's own key is stored as a synchronizable Keychain item
- **WHEN** a UI test launch saves a key on the settings page, clears it and ends
- **THEN** the synchronizable Keychain item has the same content and modification date as before

#### Scenario: Starting with a saved key

- **WHEN** the app launches in UI test mode with the argument for a saved key and the test opens the settings page
- **THEN** the AI summary section states that the user's own key is in use

### Requirement: UI test launches skip the consent page unless a test asks for it

A UI test launch SHALL start with a stored choice of not collecting records, so that the main content appears directly and no record leaves the device. A launch argument SHALL let a test start without a stored choice, so that the page asking for consent appears. A relaunch that keeps the data SHALL keep the choice made on that page.

#### Scenario: A default UI test launch goes straight to the main content

- **WHEN** a UI test launches the app without the argument for the page
- **THEN** the main content appears, and the control in settings shows that collection is off

#### Scenario: A test that needs the page

- **WHEN** a UI test launches the app with the argument for the page
- **THEN** the page is shown before the main content

### Requirement: A UI test can read the address of a web page the app opens

A launch argument SHALL make the app show the address of a web page it would open, in an alert, instead of handing the address to the browser. A UI test launch without the argument SHALL hand the address to the browser as a normal launch does.

#### Scenario: Reading the address of an opened web page

- **WHEN** a UI test launches the app with the argument for showing opened addresses and taps a link to a web page
- **THEN** an alert shows the complete address, and the browser does not open

#### Scenario: A UI test launch without the argument opens the browser

- **WHEN** a UI test launches the app without that argument and taps a link to a web page
- **THEN** the browser opens

## MODIFIED Requirements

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

### Requirement: UI test launches isolate migration files and use the primary store of the build

In UI test mode, the app SHALL place the shared database, the photo directory, the migration state file, the moved-aside directories and the cold backups in a migration directory owned by the UI test store, and SHALL NOT read or write the production locations of these files. An in-memory UI test store SHALL get a new migration directory on every launch, and resetting a file-based UI test store SHALL remove its migration directory. With an in-memory UI test store, the cold backup step SHALL be recorded as skipped.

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
