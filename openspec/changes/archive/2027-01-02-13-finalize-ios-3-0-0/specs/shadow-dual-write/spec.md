## Purpose

記錄兩份帳本並存期間的比對與修復規則已在停止寫回時全部移除，以及各規則由哪一份規格接手。不涵蓋匯入、清空與移開 (見 `legacy-store-import`)，也不涵蓋切換、舊 store 的退役與啟動時的出口 (見 `primary-store-switch`)。

## REMOVED Requirements

### Requirement: Divergence is detected per write and by a daily checksum comparison

**Reason**: After the write-back stops, SwiftData no longer receives writes, so the comparison of each write-back result and the daily checksum comparison have nothing to compare.

**Migration**: None. The switch procedure in `primary-store-switch` still compares the checksums of both stores once, on the first launch of a device that has not switched.

### Requirement: A mismatch rebuilds the shared database from SwiftData

**Reason**: A rebuild from SwiftData after the switch would discard data written only to the shared database.

**Migration**: Rebuilding before the switch stays part of "The switch happens only when both stores match" in `primary-store-switch`.

### Requirement: Shadow period statistics are kept across rebuilds

**Reason**: The statistics measured the shadow period, which ended with the switch, and fed the entry gates of earlier phases, which have been met.

**Migration**: None; the stored statistics are deleted. The import and switch results remain on the migration status screen.

### Requirement: A device that returns to SwiftData as primary first aligns SwiftData to the shared database

**Reason**: The landing runs only in a build whose constant selects SwiftData. The 3.0.0 code kept that path for tests that simulate the 2.7.0 landing, and those tests are removed together with the write-back.

**Migration**: A device that landed with such a build is recognized by a landing time recorded after the retirement, as stated in "The primary store is decided by the migration state" in `primary-store-switch`.

### Requirement: A SwiftData build does not import over a missing shared primary store

**Reason**: From 3.0.0 on no build uses SwiftData as its primary store, so the case this guarded against cannot arise in current code.

**Migration**: A missing shared database is handled by "A shared database that cannot be opened blocks the normal interface" and "A retired legacy store is imported again only at the user's request" in `primary-store-switch`.

### Requirement: A launch that cannot use the shared database still has an exit

**Reason**: The requirement distinguished builds by the store that their constant selects and marked the stores as unverified so that a later launch aligned them. From 3.0.0 on every build selects the shared database, and nothing is aligned any more.

**Migration**: The exits for an unreadable migration state file, an unwritable one and repeated interruptions are defined in `primary-store-switch` under "A launch that cannot read its migration records still has an exit", "A build from 3.0.0 on never shows the ledger from SwiftData" and "A shared database that cannot be opened blocks the normal interface".

### Requirement: An empty SwiftData store does not erase the shared database

**Reason**: From 3.0.0 on no build uses SwiftData as its primary store and no comparison runs while the app is in use, so the shadow-period form of this guard has no caller.

**Migration**: The same protection for a device that has not switched is part of "The switch happens only when both stores match" in `primary-store-switch`, where the user chooses between the shared database and moving it aside to continue without it.
