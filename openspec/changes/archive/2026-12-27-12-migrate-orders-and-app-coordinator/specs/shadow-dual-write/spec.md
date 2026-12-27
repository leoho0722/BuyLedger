## MODIFIED Requirements

### Requirement: Divergence is detected per write and by a daily checksum comparison

After every write-back, the result category of the SwiftData write SHALL be compared with that of the shared database, and for the removal of a campaign also the returned calendar event identifiers. A failed or refused SwiftData write counts as a difference. A difference SHALL be recorded as a `shadowResultMismatch` issue with the operation name, both result codes and the names of the differing fields, and SHALL request a comparison. An outcome that is unknown SHALL be recorded as a `shadowResultUnknown` issue, SHALL be treated as a write that may be missing, and SHALL request a comparison. The lookup catalog that a write returns SHALL NOT be compared, because the catalog and order count reads of the next comparison cover it. A difference that a comparison finds while a write may be missing SHALL be counted as a lost queue and not as a semantic mismatch. Once per calendar day in the device time zone, after a launch has shown the normal interface or on a return to the foreground, when the stores may be different, and when the user requests it from the status screen, the app SHALL compare both stores: the dataset checksum, the per-record hashes, the control totals per currency, and the results and order of the order, catalog, campaign, order count and reminder link reads. Strings SHALL be compared byte by byte. No result SHALL be sorted again before it is compared, except the reminder links, which are read without an order and SHALL be compared in the order of their campaign identifiers. While the migration state records SwiftData as the primary store, new writes SHALL wait only while the SwiftData row snapshot is taken and the SwiftData reads are run; the shared database SHALL be read, and photo hashes SHALL be computed, after the writes resume. Before any rebuild, a difference SHALL be recorded as a migration issue with the entity, the record identifiers and the names of the differing fields, and without values. While the migration state records the shared database as the primary store, the snapshot and the reads SHALL be completed on the shared database inside the exclusive section of the ledger writer. The photo files, including their contents, SHALL be checked outside that section, a photo that a write replaced or removed after the snapshot SHALL NOT count as damaged, SwiftData SHALL be read afterwards, and a difference SHALL be handled as defined by `primary-store-switch`.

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
