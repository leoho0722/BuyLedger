## ADDED Requirements

### Requirement: UI test launches isolate the files of the ledger

In UI test mode, the app SHALL place the shared database, the photo directory, the launch record and the moved-aside directories in a directory owned by the UI test store, and SHALL NOT read, write or delete the production locations of these files or any file that an earlier version left in Application Support. An in-memory UI test store SHALL get a new directory on every launch, and resetting a file-based UI test store SHALL remove its directory. A launch argument SHALL damage the shared database that the previous launch of a file-based UI test store left, before the launch preparation opens it.

#### Scenario: Seeded orders appear

- **WHEN** a UI test launches with a seed profile that contains orders
- **THEN** the seeded orders appear in the order list, and the shared database in the directory of the UI test store contains them

#### Scenario: A test that needs a new installation

- **WHEN** a UI test launches with the empty seed profile and the argument for the consent page, and answers the page
- **THEN** the page appears first, the order list is empty afterwards, and the settings page has no data migration entry

#### Scenario: A test that needs a damaged ledger

- **GIVEN** a previous launch with a file-based UI test store that saved orders
- **WHEN** a UI test launches again with the argument that damages the shared database, and confirms moving the ledger aside
- **THEN** the blocking screen appears first, the app then shows an empty ledger, and a relaunch with the same seed profile still shows an empty ledger

#### Scenario: Files do not survive a relaunch

- **GIVEN** a UI test launch with an in-memory store that saved an order that is not part of the seed
- **WHEN** the app is relaunched in UI test mode with the same seed profile
- **THEN** the order list shows the seeded orders without the saved one

## MODIFIED Requirements

### Requirement: Load failure injection

The app SHALL accept a launch argument that makes the declared read fail, so that the load failure view and its retry control can be exercised. The failure SHALL be injected where the shared stores read their data, so that the launch preparation reads the ledger normally and the launch still reaches the root screen. When the argument is absent, reads SHALL succeed normally. When the declared failure delays a read before failing it, whether every read or only the first one fails, the delay duration SHALL be supplied by the launch options as a launch argument and the app SHALL wait at least that duration before failing; the app SHALL NOT keep its own copy of the duration, so that the UI test that sets the duration and the timeouts derived from it share a single source.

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
- **THEN** the root screen appears, and both the order list and the customers screen show the load failure message with a retry control

#### Scenario: Only the first read of the customers screen fails

- **GIVEN** the app was launched in UI test mode with `-BLUITestLoadFailure ordersFirstReadOnly -BLUITestReadDelaySeconds 20`, and the overview started the first order read during the launch
- **WHEN** the user opens the customers screen before that read ends and taps retry after the failure appears
- **THEN** the customers screen first shows the load failure message and then the seeded customers

---
### Requirement: UI test mode activation

The app SHALL enter UI test mode only when a dedicated launch argument is present, and the entire UI test harness SHALL be excluded from release builds through conditional compilation. Activation SHALL happen in the app's launch configurator before a database or the app coordinator is created, so that every object created afterwards receives the overridden values.

#### Scenario: Normal launch is unaffected

- **WHEN** the app launches without the UI test launch argument
- **THEN** it uses the on-disk shared database and the production photo, calendar, and exchange rate objects, and collects usage records only as `telemetry-transparency` allows

#### Scenario: UI test launch activates the harness

- **WHEN** the app launches with the UI test launch argument
- **THEN** it uses a shared database in the directory owned by the UI test store and the UI test doubles for photo, calendar, and exchange rates, and initialises no telemetry

#### Scenario: Release build excludes the harness

- **WHEN** the app is built in the release configuration
- **THEN** the UI test harness symbols are absent from the product, and launching it with the UI test launch argument behaves the same as launching it without that argument

---
### Requirement: Deterministic data seeding by profile

The app SHALL accept a seed profile name as a launch argument and SHALL populate the ledger of the launch with the fixed data set that the profile declares. The empty profile SHALL write nothing and SHALL NOT create a database, so that the launch takes the same path as the first launch after an installation. A launch whose file-based UI test store already holds the data of a previous launch SHALL keep that data instead of seeding again. Every seeded date SHALL be derived from the injected reference time rather than from the system clock, so the same profile yields structurally identical data on any calendar day. An unknown or absent profile name SHALL be treated as the empty profile. Seeded master data names (order sources, categories, payment methods, reconciliation statuses, fee items) and the master data values that seeded orders reference, including the fee entry names on seeded orders and the fee item and payment method names in seeded order source configurations, SHALL be user data as a user would type it, and SHALL NOT be String Catalog keys.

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

Each UI test mode launch SHALL start with the settings declared by its launch arguments and the default value of every other setting. A launch with an in-memory store SHALL also start from a ledger that holds only the seed. A launch with a file-based UI test store SHALL keep the ledger data of the previous launch unless the launch asks to reset the store. The app SHALL NOT read or write the production ledger in UI test mode.

#### Scenario: Data created in one launch does not survive

- **WHEN** a test creates an order in UI test mode with an in-memory store and the app is relaunched with the same launch arguments
- **THEN** the orders list contains only the orders declared by the seed profile, and the created order is absent

#### Scenario: Settings do not leak between launches

- **WHEN** a test switches the app language to English and the app is relaunched without a language launch argument
- **THEN** the app displays its default language

---
### Requirement: UI test seeds are written to the shared database

A UI test launch SHALL write its seed data directly to the shared database through a debug-only entry of the shared code, using seed definitions kept in shared code. A launch whose directory already contains a shared database file SHALL NOT write seed data, even when the ledger is empty or cannot be opened.

#### Scenario: A default UI test launch

- **WHEN** a UI test launches the app with a seed profile
- **THEN** the seed data is written to the shared database, and the screens show the profile's data

#### Scenario: Relaunching with a file-based store

- **GIVEN** a file-based UI test store whose previous launch was seeded and then saved one more order
- **WHEN** the app is relaunched with the same seed profile and without a reset
- **THEN** the order list shows the seeded orders and the saved order

## REMOVED Requirements

### Requirement: UI test launches isolate migration files and use the primary store of the build

**Reason**: The migration files and the launch argument `-BLUITestMigration` are removed.
**Migration**: "UI test launches isolate the files of the ledger" replaces it.
