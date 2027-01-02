## MODIFIED Requirements

### Requirement: A device backup precedes every build that changes the data flow

Before a build that changes how data is written, or that upgrades or deletes stored data, is installed on the device holding the production data, an unencrypted Finder backup of that device SHALL be made, the directory of the shared database, including its photo files, SHALL be extracted from the backup through its `Manifest.db` into a directory outside the repository, and the extracted database SHALL be opened read-only to confirm that it contains orders and that every photo file it refers to is present. A build that only changes the precision of newly computed or newly entered values, without changing the schema or the write paths, such as 2.6.0, SHALL NOT require this backup. The backup and extracted files SHALL NOT be committed or uploaded anywhere. Downloading the application container through Xcode SHALL NOT be relied on, because a TestFlight installation lacks the development entitlement that container download requires. The steps that restore a backup SHALL be documented.

#### Scenario: Installing the 2.6.0 build

- **WHEN** the 2.6.0 build, whose only data-related changes are the rounding of newly merged and newly entered fee rates and the conversion of new quotes, is about to be installed
- **THEN** no device backup is required before installing it

#### Scenario: Installing the build that removes SwiftData

- **WHEN** 3.0.0 (433) is about to be installed on the device
- **THEN** a Finder backup exists from that day, the shared database extracted from it opens read-only with a non-zero number of orders, every photo file that it refers to is present, and the number of ledgers moved aside on the device was confirmed to be 0 or was accepted by the user

#### Scenario: A build that does not change the data flow

- **WHEN** a build only changes presentation code and neither how data is written nor the stored data
- **THEN** the backup step is not required before installing it

---
### Requirement: Every rollback target build stays installable

Each build that a migration change names as its rollback target SHALL have its upload date and its TestFlight expiry date, ninety days after upload, recorded in the change that relies on it. Before a phase starts and before its gate is evaluated, every rollback target that the phase relies on SHALL be checked, and a target that would expire before the end of the planned observation period SHALL be renewed before it expires by uploading it again from a short-lived branch that is created from its tag and changes only the build number. The build number of every upload, renewal or not, SHALL be one more than the highest build number among all build tags. A build that cannot open the schema version of the shared database on the device SHALL NOT serve as a rollback target. From 3.0.0 (433) on, which upgrades the shared database to version 2, no earlier build SHALL be a rollback target: a problem is corrected by a new build, and the last resort is the Finder backup that was made before the installation.

#### Scenario: A rollback target is about to expire

- **GIVEN** the rollback target of Phase 4 was uploaded 70 days ago and Phase 4 is planned to need at least 30 more days
- **WHEN** the Phase 4 gate is evaluated
- **THEN** the build is uploaded again from its tag with only a new build number, and the new build and its expiry date are recorded before the phase continues

#### Scenario: A problem after the upgrade to schema version 2

- **GIVEN** 3.0.0 (433) has upgraded the ledger on the device
- **WHEN** a problem is found in that build
- **THEN** a new build corrects it, and 3.0.0 (432) or an earlier build is not installed over it

## REMOVED Requirements

### Requirement: The legacy store audit reads only a backup copy and reports no personal content

**Reason**: The tool reads only SwiftData stores, which no longer exist.
**Migration**: None. A backup is checked as "A device backup precedes every build that changes the data flow" defines.
