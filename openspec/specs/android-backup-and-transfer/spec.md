# android-backup-and-transfer Specification

## Purpose

定義 Android App 的系統備份規則：雲端備份與裝置直傳各自包含哪些資料、雲端備份的加密條件、備份時 App 的啟動模式、備份前如何讓資料庫檔完整、資料庫毀損時如何中止備份，以及只還原資料庫時照片紀錄的處理。App 的畫面不說明系統備份，也不顯示備份的狀態。不涵蓋 App 內的匯出匯入與雲端同步 (3.0.0 之後另立規格)，也不涵蓋 iOS 的裝置備份 (見 `primary-store-switch` 與 `legacy-store-import`)。

## Requirements

### Requirement: Cloud backup excludes order photos and device transfer includes them

The Android app SHALL declare data extraction rules in which the cloud backup runs only when the device supports end-to-end encryption, excludes the photo directory `BuyLedger-shared/OrderPhotos/` and the `LedgerMovedAside/` directory and includes the shared database and the app preferences, and in which device-to-device transfer includes the shared database, the app preferences, the photo directory and the `LedgerMovedAside/` directory. The app SHALL NOT request the large backup quota.

#### Scenario: Reading the declared rules

- **WHEN** the data extraction rules of the release build are read
- **THEN** the cloud backup section requires encryption capabilities and excludes `BuyLedger-shared/OrderPhotos/` and `LedgerMovedAside/`, and no device transfer section limits the content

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

---
### Requirement: The database file in a backup is complete

The Android app SHALL declare that backup and restore run in restricted mode, so that only the base application class is created during them, and the application class SHALL NOT open the shared database or start a photo cleanup when it is created. When the user opens the app in the process of a running backup or restore, the activity SHALL finish itself without showing the ledger, without opening the shared database and without terminating the process. The backup agent SHALL NOT depend on the custom application class or on dependency injection.

A shared database that is corrupted or has no content SHALL NOT be handed over for a backup: when the shared database file exists, the backup agent SHALL check that it is not empty and SHALL run a quick integrity check on it before it hands over any file, opening it without the default corruption handler. When the shared database file does not exist but order photos or a write-ahead log with content remain in its directory, the agent SHALL treat the ledger as lost and SHALL abort the backup in the same way. When the file is empty, opening it reports corruption, the check does not pass or its schema version is 0, the agent SHALL abort the backup by throwing, without handing over any file and without changing or deleting the database file. When the check passes, the agent SHALL checkpoint the write-ahead log of the shared database into the database file before the files are collected; a checkpoint that fails for another reason than corruption SHALL be written to the system log and SHALL NOT stop the backup.

#### Scenario: Backing up after recent writes

- **GIVEN** orders were written and the write-ahead log is not empty
- **WHEN** a full backup runs
- **THEN** the write-ahead log is empty after the checkpoint and the backed up database file contains the recent orders

#### Scenario: Backing up a corrupted database

- **GIVEN** the header of the database file was overwritten
- **WHEN** a full backup runs
- **THEN** the agent throws before any file is handed over, and the SHA-256 of the database file is unchanged

#### Scenario: Backing up a database with a damaged page

- **GIVEN** the header of the database file is intact and one of its pages was overwritten, so that the quick integrity check does not pass
- **WHEN** a full backup runs
- **THEN** the backup is aborted in the same way as for a damaged header

#### Scenario: Backing up before the first launch

- **GIVEN** the app was installed and never opened, so that no shared database file exists
- **WHEN** a full backup runs
- **THEN** the backup is not aborted and no database file is created

#### Scenario: Backing up a database without content

- **GIVEN** the database file exists and either has 0 bytes or has the schema version 0
- **WHEN** a full backup runs
- **THEN** the agent throws before any file is handed over, and the database file is unchanged

#### Scenario: Backing up after the database file went missing

- **GIVEN** no database file exists, and a photo file or a write-ahead log with content exists
- **WHEN** a full backup runs
- **THEN** the agent throws before any file is handed over

#### Scenario: Opening the app while the system is backing it up

- **GIVEN** the system created the process with the base application class for a backup or a restore
- **WHEN** the user opens the app in that process
- **THEN** the activity finishes itself and the app does not crash
