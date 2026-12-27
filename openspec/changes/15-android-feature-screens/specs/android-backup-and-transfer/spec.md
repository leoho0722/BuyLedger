## MODIFIED Requirements

### Requirement: Cloud backup excludes order photos and device transfer includes them

The Android app SHALL declare data extraction rules in which the cloud backup runs only when the device supports end-to-end encryption, excludes the photo directory `BuyLedger-shared/OrderPhotos/`, the `LedgerMovedAside/` directory, the crash reports in `.crashlytics.v3/`, the memory snapshots of the system in `profiling/` and the databases in which the telemetry SDKs keep usage records and records waiting to be sent, and includes the shared database and the app preferences, and in which device-to-device transfer includes the shared database, the app preferences, the photo directory and the `LedgerMovedAside/` directory. The app SHALL NOT request the large backup quota.

#### Scenario: Reading the declared rules

- **WHEN** the data extraction rules of the release build are read
- **THEN** the cloud backup section requires encryption capabilities and excludes `BuyLedger-shared/OrderPhotos/`, `LedgerMovedAside/`, `.crashlytics.v3/`, `profiling/` and the databases `com.google.android.datatransport.events`, `google_app_measurement.db` and `google_app_measurement_local.db`, and no device transfer section limits the content

#### Scenario: Backing up after a database was moved aside

- **GIVEN** `files/LedgerMovedAside/` holds a corrupted database and 30 MB of photos, and the current ledger is healthy
- **WHEN** a cloud backup runs
- **THEN** the backup completes without exceeding the backup quota and contains no file from `LedgerMovedAside/`

#### Scenario: Restoring from the cloud backup

- **GIVEN** a ledger with two orders, one of them with a photo, backed up through the local backup transport with encryption
- **WHEN** the app is reinstalled and the backup is restored
- **THEN** the content of every table of the ledger equals the content before the backup, no photo file exists before the app is opened, and the photo row is read as missing

#### Scenario: Device-to-device transfer

- **GIVEN** the same ledger
- **WHEN** a device-to-device transfer is simulated with the official test procedure
- **THEN** the content of every table of the ledger is equal and the photo file is present with the same SHA-256
