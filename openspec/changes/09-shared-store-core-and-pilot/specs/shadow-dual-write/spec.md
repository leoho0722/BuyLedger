## Purpose

定義兩份帳本並存期間的比對與修復規則：如何發現每一筆寫入與每日比對的不符、以 SwiftData 為主時如何重建共用資料庫、影子期統計的內容、啟動時不能使用共用資料庫的出口，以及曾以共用資料庫為主要來源的裝置回到 SwiftData 時的落地程序。不涵蓋第一次匯入 (見 `legacy-store-import`)，也不涵蓋帳本寫入的順序、切換與寫回 (見 `primary-store-switch`)。

## MODIFIED Requirements

### Requirement: Divergence is detected per write and by a daily checksum comparison

After every write-back, the result category of the SwiftData write SHALL be compared with that of the shared database, and for the removal of a campaign also the returned calendar event identifiers. A failed or refused SwiftData write counts as a difference. A difference SHALL be recorded as a `shadowResultMismatch` issue with the operation name, both result codes and the names of the differing fields, and SHALL request a comparison. An outcome that is unknown SHALL be recorded as a `shadowResultUnknown` issue, SHALL be treated as a write that may be missing, and SHALL request a comparison. The lookup catalog that a write returns SHALL NOT be compared, because the catalog and order count reads of the next comparison cover it. A difference that a comparison finds while a write may be missing SHALL be counted as a lost queue and not as a semantic mismatch. Once per calendar day in the device time zone, after a launch has shown the normal interface or on a return to the foreground, when the stores may be different, and when the user requests it from the status screen, the app SHALL compare both stores: the dataset checksum, the per-record hashes, the control totals per currency, and the results and order of the order, catalog, campaign, order count and reminder link reads. Strings SHALL be compared byte by byte. No result SHALL be sorted again before it is compared, except the orders affected by an edit of reference data, whose order SwiftData does not define and which SHALL be compared by order identifier. While the migration state records SwiftData as the primary store, new writes SHALL wait only while the SwiftData row snapshot is taken and the SwiftData reads are run; the shared database SHALL be read, and photo hashes SHALL be computed, after the writes resume. Orders whose photos differ SHALL be read again after the held writes were applied, and SHALL be reported only when they still differ. Before any rebuild, a difference SHALL be recorded as a migration issue with the entity, the record identifiers and the names of the differing fields, and without values. While the migration state records the shared database as the primary store, the snapshot, the reads and the checks of the photo files, including the content checks, SHALL be completed on the shared database inside the exclusive section of the ledger writer, because a write that replaces a photo deletes the previous file, SwiftData SHALL be read afterwards, and a difference SHALL be handled as defined by `primary-store-switch`.

#### Scenario: A shared rule diverges

- **GIVEN** a shared repository that leaves the campaign name on orders when a campaign is removed
- **WHEN** a campaign used by orders is removed and the comparison runs
- **THEN** a mismatch issue names the order entity, the identifiers of the affected orders and the campaign names field, without the campaign name

#### Scenario: No comparison twice on the same day

- **GIVEN** a comparison already ran today and the persisted sequences are equal
- **WHEN** the app returns to the foreground again on the same day
- **THEN** no automatic comparison runs

#### Scenario: The app is closed after every use

- **GIVEN** no comparison ran today
- **WHEN** the app launches and shows the normal interface
- **THEN** one comparison runs after the import request

#### Scenario: A photo changes during the comparison

- **GIVEN** a comparison that has taken its snapshot
- **WHEN** the user replaces the photo of an order before its photo hash is computed
- **THEN** the photo is compared as it was at the snapshot and no mismatch is recorded, and the replacement is written back after the comparison

#### Scenario: The app stays open past midnight

- **GIVEN** the app stayed in memory since yesterday and no comparison ran today
- **WHEN** the app returns to the foreground
- **THEN** a comparison runs

#### Scenario: A read returns different content

- **GIVEN** a shared repository whose order read omits one order
- **WHEN** the comparison runs
- **THEN** a `shadowReadMismatch` issue names the order read and the identifier of the missing order

#### Scenario: A write-back fails

- **GIVEN** the shared database is the primary store and the SwiftData save of one write-back fails
- **WHEN** the write-back has ended
- **THEN** a `shadowResultMismatch` issue names the operation and both result codes, and a comparison runs without waiting for the next day

#### Scenario: The catalog order differs after a write

- **GIVEN** a shared catalog read that orders two categories differently from SwiftData
- **WHEN** a category is added and the next comparison runs
- **THEN** no issue is recorded for the write, and a `shadowReadMismatch` issue names the catalog read and the category list

#### Scenario: The app is terminated before a write is repeated

- **GIVEN** the user saved an order and the app was terminated before the write-back
- **WHEN** the app launches again
- **THEN** a comparison runs without waiting for the next day, the queue loss count increases by 1, and the mismatch count does not change

#### Scenario: The app is terminated before a different result is compared

- **GIVEN** a write-back returned a different result and the app was terminated before the requested comparison ran
- **WHEN** the app launches again on the same day
- **THEN** a comparison runs and the mismatch count increases by 1

#### Scenario: A failed write before a termination

- **GIVEN** a write that failed on the shared database, so that SwiftData received no write
- **WHEN** the app is terminated and launches again on the same day
- **THEN** no comparison runs because of that write

### Requirement: A launch that cannot use the shared database still has an exit

When the migration state file is missing, a new one cannot be written, and the available facts show SwiftData as the primary store, a build whose constant selects SwiftData SHALL show the normal interface, write only SwiftData and leave the shared database unchanged, and a build whose constant selects the shared database SHALL show the blocking screen for an unavailable state file. When the migration state file exists but cannot be read, or the primary store cannot be determined, the app SHALL show a blocking screen, SHALL NOT change the migration state file or either database, and SHALL offer a retry and to continue with the data on this device; continuing SHALL keep the unreadable file under another name. When SwiftData cannot be opened either, the blocking screen SHALL offer only the retry, because recovering SwiftData first and then continuing would move aside a shared database that may be intact, and the app SHALL mark the stores as unverified so that a later launch aligns them before it writes back.

The app SHALL count a launch before it opens or moves the shared database and SHALL reset the count only when that finished. After three consecutive launches that did not finish it, the app SHALL NOT open the shared database: a build whose constant selects SwiftData SHALL show the normal interface when SwiftData is the primary store, and every other combination SHALL show a blocking screen with an exit. The skipped launch SHALL NOT reset the count. Within one launch, each decision that changes a file SHALL run at most once, and once more for each retry that the user requests.

Every blocking screen except the one for a newer migration state SHALL offer at least one action, SHALL show the order counts of both stores, and SHALL mark a count that cannot be read as unavailable. An action SHALL be ignored when the reason for the blocking screen changed after the action was offered.

#### Scenario: The migration state file cannot be read

- **GIVEN** a migration state file that exists and cannot be read
- **WHEN** the app launches
- **THEN** the blocking screen offers a retry and continuing with the data on this device, and no file was written

#### Scenario: Opening the shared database keeps terminating the app

- **GIVEN** SwiftData is the primary store and the last three launches were terminated while the shared database was opened
- **WHEN** a build whose constant selects SwiftData launches two more times
- **THEN** both launches show the normal interface without opening the shared database

#### Scenario: Opening the shared database keeps terminating a build that uses it

- **GIVEN** SwiftData is the primary store and the last three launches were terminated while the shared database was opened
- **WHEN** a build whose constant selects the shared database launches two more times without a retry
- **THEN** both launches show the blocking screen without opening the shared database

#### Scenario: A repair that keeps failing

- **GIVEN** the landing time cannot be written to the migration metadata
- **WHEN** the app launches
- **THEN** the write is attempted once and the normal interface appears

#### Scenario: Two windows offer different actions

- **GIVEN** two windows that show the same blocking screen
- **WHEN** the user retries in one window, the reason changes, and the user then confirms the earlier action in the other window
- **THEN** the earlier action has no effect

#### Scenario: Neither the migration state file nor SwiftData can be used

- **GIVEN** a migration state file that cannot be read and a SwiftData store that cannot be opened
- **WHEN** the blocking screen appears
- **THEN** it offers only a retry and states that one copy of the data cannot be opened

## REMOVED Requirements

### Requirement: Writes are repeated on the shared database through the shared repositories

**Reason**: A build from 3.0.0 on accepts ledger writes only while the shared database is the primary store. A device that has not switched shows a blocking screen, so no write starts with SwiftData, and the mirrored services that repeated it on the shared database are removed. The 2.7.0 build keeps this behaviour in its own code.

**Migration**: Services and shared stores write through the ledger writer, and SwiftData receives each committed write afterwards, as defined in `primary-store-switch` under "Every ledger write passes through one ledger writer" and "Writes are written back to SwiftData after the switch". What a device sees before the switch is defined there under "A build from 3.0.0 on never shows the ledger from SwiftData".

### Requirement: Shared writes follow the order of the SwiftData writes

**Reason**: The order of the writes is now the order in which the shared database commits them, which the ledger writer fixes for services and shared stores alike. No write starts with SwiftData any more.

**Migration**: `primary-store-switch` defines the write intent sequence, the exclusive section and the background execution time under "Every ledger write passes through one ledger writer", and the applied sequence and the stores that count as possibly different under "Writes are written back to SwiftData after the switch". The lost queue count is defined in this capability under "Divergence is detected per write and by a daily checksum comparison".
