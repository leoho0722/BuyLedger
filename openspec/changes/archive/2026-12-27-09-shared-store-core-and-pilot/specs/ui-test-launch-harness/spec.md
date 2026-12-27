## MODIFIED Requirements

### Requirement: UI test launches isolate migration files and use the primary store of the build

In UI test mode, the app SHALL place the shared database, the photo directory, the migration state and sequence files, the moved-aside directories and the cold backups in a migration directory owned by the UI test store, and SHALL NOT read or write the production locations of these files. An in-memory UI test store SHALL get a new migration directory on every launch, and resetting a file-based UI test store SHALL remove its migration directory. With an in-memory UI test store, the cold backup step SHALL be recorded as skipped.

In a build whose constant selects the shared database, a UI test launch SHALL complete the import from the seeded data and record the switch before the root screen appears, so that the app runs with the same primary store as the build under test. The launch argument `-BLUITestMigration` SHALL accept `switched`, which is the default, and `notSwitched`, which SHALL use a file-based UI test store and SHALL report no free space, so that the switch is aborted by the same check as on a device and the blocking screen appears.

#### Scenario: Seeded orders appear with the shared database as primary

- **GIVEN** a build whose primary store is the shared database
- **WHEN** a UI test launches with the default seed profile and without a migration launch argument
- **THEN** the seeded orders appear in the order list, and the shared database in the migration directory contains them

#### Scenario: A test that needs an aborted switch

- **WHEN** a UI test launches with `-BLUITestMigration notSwitched`
- **THEN** the blocking screen states that the data migration has not finished because of missing free space, no ledger screen exists, and its entry opens the migration status screen

#### Scenario: Migration files do not survive a relaunch

- **GIVEN** a UI test launch with an in-memory store that recorded the switch and saved an order that is not part of the seed
- **WHEN** the app is relaunched in UI test mode with the same seed profile
- **THEN** the order list shows the seeded orders without the saved one, and the number of write-backs on the migration status screen is 0

#### Scenario: Saving an order in a UI test launch

- **GIVEN** a UI test launch without a migration launch argument
- **WHEN** a UI test saves an order
- **THEN** the number of write-backs on the migration status screen increases by 1

### Requirement: Load failure injection

The app SHALL accept a launch argument that makes the declared read fail, so that the load failure view and its retry control can be exercised. The failure SHALL be injected where the screens read their data, for screens backed by TCA features and by shared stores alike, so that the import, the switch and the comparisons read the stores normally and the launch still reaches the root screen. When the argument is absent, reads SHALL succeed normally. When the declared failure delays each read before failing, the delay duration SHALL be supplied by the launch options as a launch argument and the app SHALL wait at least that duration before failing; the app SHALL NOT keep its own copy of the duration, so that the UI test that sets the duration and the timeouts derived from it share a single source.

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

- **GIVEN** the app was launched in UI test mode with `-BLUITestLoadFailure ordersFirstReadOnly`
- **WHEN** the user opens the customers screen and taps retry
- **THEN** the customers screen first shows the load failure message and then the seeded customers
