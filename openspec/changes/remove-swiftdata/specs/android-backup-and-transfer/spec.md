## MODIFIED Requirements

### Requirement: The database file in a backup is complete

The Android app SHALL declare that backup and restore run in restricted mode, so that only the base application class is created during them, and the application class SHALL NOT open the shared database or start a photo cleanup when it is created. When the user opens the app in the process of a running backup or restore, the activity SHALL finish itself without showing the ledger, without opening the shared database and without terminating the process. The backup agent SHALL NOT depend on the custom application class or on dependency injection.

A shared database that is corrupted or has no content SHALL NOT be handed over for a backup: when the shared database file exists, the backup agent SHALL check that it is not empty and SHALL run a quick integrity check on it before it hands over any file, opening it without the default corruption handler. When the shared database file does not exist but order photos or a write-ahead log with content remain in its directory, or the app recorded that a ledger was opened before, the agent SHALL treat the ledger as lost and SHALL abort the backup in the same way. When the file is empty, opening it reports corruption, the check does not pass or its schema version is 0, the agent SHALL abort the backup by throwing, without handing over any file and without changing or deleting the database file. When the check passes, the agent SHALL checkpoint the write-ahead log of the shared database into the database file before the files are collected; a checkpoint that fails for another reason than corruption SHALL be written to the system log and SHALL NOT stop the backup.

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

#### Scenario: Backing up while the ledger is missing

- **GIVEN** the app recorded that a ledger was opened before, no database file and no photo file exist, and the user has not confirmed to start with an empty ledger
- **WHEN** a full backup runs
- **THEN** the agent throws before any file is handed over, so that this backup does not replace an earlier one that contains the ledger

#### Scenario: Opening the app while the system is backing it up

- **GIVEN** the system created the process with the base application class for a backup or a restore
- **WHEN** the user opens the app in that process
- **THEN** the activity finishes itself and the app does not crash
