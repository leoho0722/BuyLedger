# android-app Specification

## Purpose

定義 Android App 的基礎：與共用模組的組合建置、共用模組的啟動方式、資料存放位置、平台綁定的放法、裝置時區的來源、啟動階段與資料庫毀損時的處理、共用 Store 在 Compose 畫面中的持有與收集方式，以及畫面關閉後寫入失敗的通知。不涵蓋備份與裝置轉移 (見 `android-backup-and-transfer`)，也不涵蓋 Store 本身的規則 (見 `shared-presentation-store`)。

## Requirements

### Requirement: Both platforms start the shared modules from one module list

The shared modules SHALL be registered for dependency injection through the one entry point of the bridge module, which combines the shared module list with the platform bindings it is given. The iOS entry point and the Android application SHALL both call that entry point and SHALL add only their own platform bindings to it. The Android application SHALL NOT register the iOS-only modules, the legacy importer or a write-back. The Android app SHALL create every shared store through the bridge module, so that the dependencies of a store are listed in one place for both platforms. Every platform capability that the shared modules depend on SHALL have an Android binding; a capability that the Android app does not provide yet SHALL be bound to an implementation that reports it as unavailable, so that the screens show their empty or hidden state. The bridge module SHALL require every platform capability from the Android app, so that an app that leaves one out does not compile.

#### Scenario: Verifying the Android graph

- **WHEN** the unit test of the bridge module starts the shared modules with the production Android platform module and creates each shared store once
- **THEN** every store is created, and leaving out the registration of one platform capability makes the test fail and names the missing type

#### Scenario: A platform capability is not supplied

- **WHEN** the Android app builds its platform bindings without one of the platform capabilities
- **THEN** the app does not compile

#### Scenario: Creating every store with the production bindings

- **WHEN** an instrumented test creates each shared store once from an isolated environment that uses the production Android platform bindings, and closes it
- **THEN** every store is created

#### Scenario: A capability that is not provided yet

- **GIVEN** the exchange rate capability is bound to the unavailable implementation
- **WHEN** a shared store asks it for the latest rates
- **THEN** the request finishes with an unavailable failure and the store shows its empty state

#### Scenario: The iOS entry point

- **WHEN** the iOS simulator test starts the shared modules and resolves every accessor
- **THEN** every accessor resolves

---
### Requirement: Android keeps the ledger in app-private storage

The Android app SHALL store the shared database as `BuyLedger-shared.db` in the directory `BuyLedger-shared/` under the app's files directory and the order photos in `OrderPhotos/` inside that directory. That directory SHALL hold nothing that does not belong to the ledger, so that moving it aside moves the whole ledger and nothing else. The Android app SHALL start from an empty ledger and SHALL NOT read data from any other app or from shared storage. The database SHALL be opened by the launch preparation and SHALL NOT be opened when the application process starts.

#### Scenario: First launch on a new device

- **WHEN** the Android app is launched for the first time
- **THEN** `files/BuyLedger-shared/BuyLedger-shared.db` is created in the app's private storage, the ledger contains no orders, the launch preparation reports that no legacy data exists, and no import runs

---
### Requirement: The Android app uses one time zone for dates and for shared calculations

The Android app SHALL read the time zone of the device in one place, and SHALL use it both to format the dates on its screens and as the calendar source of the shared modules. When the time zone of the device changes while the app process is alive, both SHALL use the new time zone without a restart, and the app SHALL report a significant time change to the shared modules after the calendar source returns the new time zone. When the system delays the notification because the process is cached, both SHALL use the new time zone after the process leaves the cached state.

#### Scenario: The user changes the time zone while the customer list is open

- **GIVEN** the customer list shows the date of the last order in the time zone of the device
- **WHEN** the time zone of the device changes so that the order falls on another day
- **THEN** the customer list shows the date in the new time zone

#### Scenario: The shared modules receive the change

- **WHEN** the time zone of the device changes while a shared store observes the environment events
- **THEN** the store receives one significant time change, and the calendar source returns the new time zone when the store reads it

---
### Requirement: Names are ordered with locale-aware numeric collation on Android

The Android name ordering binding SHALL compare names with the ICU collator of the current app language, with numeric collation enabled. Letter case SHALL decide the order only between names that are otherwise equal, with the lower case letter first, as in the order that the iOS app records. When two different names still compare as equal under the collator, the binding SHALL order them by their Unicode code points, so that the order is always the same.

#### Scenario: Ordering the recorded ASCII names

- **WHEN** the names that appear in the recorded `customer-rows`, `campaign-summary` and `insights-stats` fixtures are sorted with the Android binding
- **THEN** the order equals the recorded order

##### Example: numbers and letter case

- **GIVEN** the names `Item 10`, `item 2` and `Item 1`
- **WHEN** they are sorted
- **THEN** the order is `Item 1`, `item 2`, `Item 10`

#### Scenario: Names that differ only in letter case

- **GIVEN** the names `amy` and `Amy`
- **WHEN** they are sorted in either input order
- **THEN** the result is `amy`, `Amy` both times

---
### Requirement: A screen holds its shared store across configuration changes

Each Android screen SHALL obtain its shared store through a holder that belongs to its navigation entry and survives configuration changes. Two entries of the same screen type SHALL have separate stores. The screen SHALL collect the store state with lifecycle awareness and SHALL take the store outputs only while it is at least started; an output sent while the screen is not started SHALL be delivered once after the screen is started again. The store SHALL be closed exactly once when its navigation entry is removed from the back stack. Outputs that the screen has not taken by then SHALL be taken before the store is closed and SHALL be handled once after it is closed, in the same way as an output that the screen receives. A write that is in progress when the store is closed SHALL NOT be cancelled, and neither closing a screen nor moving the app to the background SHALL wait for it. Switching tabs SHALL keep the back stacks and the stores of the other tabs. A sheet or a dialog that has its own store SHALL be an entry of the back stack and SHALL follow the same rules.

#### Scenario: Rotating the customer list

- **GIVEN** the customer list is shown
- **WHEN** the device is rotated
- **THEN** the same store instance keeps serving the screen and no new load is started

#### Scenario: Leaving a screen

- **WHEN** the navigation entry of a screen is removed from the back stack
- **THEN** its store is closed once

#### Scenario: Leaving a screen with an output that was not taken

- **GIVEN** a test screen whose store sent an output that the screen has not taken
- **WHEN** the navigation entry of the screen is removed from the back stack
- **THEN** the coordinator handles that output exactly once, after the store is closed

#### Scenario: A write that finishes after the screen was left

- **GIVEN** a test screen whose store started a write that has not finished
- **WHEN** the navigation entry of the screen is removed and the write then succeeds
- **THEN** the written content is in the ledger, and no notice is shown

#### Scenario: Two entries of the same screen type

- **GIVEN** two entries of the same test screen type with different arguments on the back stack
- **WHEN** the top entry sends an intent
- **THEN** only the store of the top entry receives it, and the two stores are different instances

#### Scenario: An output sent while the app is in the background

- **GIVEN** a screen whose store sends an output while the app is in the background
- **WHEN** the app returns to the foreground
- **THEN** the screen receives that output once

#### Scenario: Switching tabs

- **GIVEN** a tab whose back stack has two entries
- **WHEN** the user switches to another tab and back
- **THEN** the back stack still has two entries and the stores are the same instances

#### Scenario: Rotating while a sheet is open

- **GIVEN** a test sheet with its own store is open
- **WHEN** the device is rotated
- **THEN** the sheet is still open and the same store instance keeps serving it

#### Scenario: Closing a sheet with the back gesture

- **GIVEN** a test sheet whose store sent an output that was not taken
- **WHEN** the user closes the sheet with the back gesture
- **THEN** the coordinator handles that output exactly once and the store is closed once

---
### Requirement: One session store of the process decides what the app shows

The Android app SHALL keep one shared app session store for the whole process. The store SHALL be created when the first activity is created and SHALL NOT be created when the application process starts, because creating it starts the launch preparation. The root screen SHALL follow the launch phase of that store, and no store that reads or writes the ledger SHALL be created before that phase reports that the data is available. The app SHALL report the scene phase of the whole process to the store, once right after creating it and then after every change, and recreating an activity because of a configuration change SHALL NOT be reported as moving to the background.

#### Scenario: Rotating during the launch

- **GIVEN** the launch preparation is running
- **WHEN** the device is rotated
- **THEN** the same session store keeps serving the root screen, the preparation does not start again, and no background phase is reported

#### Scenario: The process starts without an activity

- **WHEN** the application process is created without an activity
- **THEN** no session store exists and the shared database is not opened

---
### Requirement: A write that fails after its screen was closed is reported once

When a write fails after its screen was closed, the Android app SHALL show one notice above the current screen that a change on the screen that was just left was not saved. The notice SHALL be shown by the root of the app and not by a screen, SHALL wait until no sheet or dialog is open and the app is not locked, SHALL combine all failures that were not reported yet into one notice, and SHALL NOT contain a name or an amount. After the user dismisses the notice, the reported failures SHALL NOT be shown again, and a failure that happens while the notice is shown SHALL be reported by another notice.

#### Scenario: One write fails after the screen was left

- **GIVEN** a test screen whose store started a write, and the navigation entry of that screen was removed
- **WHEN** the write fails
- **THEN** the notice is shown once above the current screen, and it is not shown again after it is dismissed

#### Scenario: Two writes fail while a sheet is open

- **GIVEN** a sheet is open, and two writes of screens that were already left fail
- **WHEN** the user closes the sheet
- **THEN** one notice is shown for both failures

#### Scenario: Another write fails while the notice is shown

- **GIVEN** the notice for one failure is shown
- **WHEN** another write of a screen that was already left fails, and the user dismisses the notice
- **THEN** a notice is shown for the second failure

---
### Requirement: A corrupted ledger database is never deleted automatically

On launch, the Android app SHALL open an existing shared database without creating one and SHALL run a quick integrity check before the normal interface appears. When a ledger exists and its database is not usable, the app SHALL keep the database files and the photos unchanged and SHALL show the database failure screen instead of an empty ledger. The app SHALL find out that the ledger is not usable before it opens a connection through which the system writes to the file, because the system records the device language in the database file when that language differs from the recorded one.

The app SHALL treat the ledger as damaged when SQLite reports that the file is corrupted or is not a database, when the quick integrity check completes and does not pass, when the database file is missing or has no schema while photo files exist, or when the database file is missing or empty while its write-ahead log has content. A file whose schema version is newer than the app supports SHALL NOT be treated as damaged. The app SHALL treat every other failure to open the file or to complete the check, such as missing storage space, a read or write error or a locked file, as a ledger that cannot be opened this time. A database file that is missing or has no schema and matches none of these conditions belongs to a first launch or an interrupted creation, and the app SHALL create an empty ledger.

When the ledger is damaged, the screen SHALL state that the database is damaged or lost its content and that the original files stay on the device, and SHALL offer no retry. When the ledger cannot be opened this time, the screen SHALL state that no damage was found, SHALL ask the user to check the storage space, and SHALL offer a retry as the first option. When the schema version is newer than the app supports, the screen SHALL ask the user to install a newer version of the app and SHALL offer no retry. The screen SHALL NOT suggest uninstalling the app and SHALL NOT mention the system backup, because the app cannot tell what that backup contains. When a retry fails for the same reason or a move does not complete, the screen SHALL state the actual reason and that the operation did not finish, and SHALL announce that statement to screen readers each time. When a confirmed move did not move the directory, that statement SHALL also say that the next launch continues the move and, when a retry is offered, that the retry keeps the original ledger.

Below the retry, when it is offered, the screen SHALL offer a user-confirmed move of the whole ledger directory, with the database files and the photos, to a dated directory under `LedgerMovedAside/` in the app's files directory, after which the app starts with an empty ledger; the confirmation SHALL state that the files and the photos are kept under another name and are not deleted. The move SHALL NOT open or read the database that is moved. The app SHALL record the target of the move and the reason before it moves anything, and when the move is interrupted, the next launch SHALL complete it with the same target before it opens a database. When the recorded target and a database file at the original location both exist, the move is complete, and the app SHALL delete the record and SHALL open the ledger as usual, even when the record cannot be deleted. When the user retries before a recorded move has moved the directory, the app SHALL cancel the move by deleting the record, and SHALL NOT open the ledger when the record cannot be deleted or its deletion was not written to the storage device. The app SHALL NOT delete the moved files.

#### Scenario: Launching with a corrupted database file

- **GIVEN** the header of `BuyLedger-shared.db` was overwritten
- **WHEN** the app is launched
- **THEN** the database failure screen states that the ledger is damaged and the SHA-256 of the database file is unchanged

#### Scenario: Launching with a damaged page

- **GIVEN** the header of `BuyLedger-shared.db` is intact and the quick integrity check does not pass
- **WHEN** the app is launched
- **THEN** the database failure screen is shown before any order list or customer list appears

#### Scenario: The device language changed before a ledger that cannot be used is opened

- **GIVEN** the ledger was last opened with another device language
- **WHEN** the app opens the ledger
- **THEN** the ledger is reported as not usable and the content of the database file is unchanged

##### Example: damaged page

- **GIVEN** the ledger was last opened in Japanese, one table page of `BuyLedger-shared.db` is damaged, and the device language is Traditional Chinese
- **WHEN** the app opens the ledger
- **THEN** the ledger is reported as damaged and every byte of the file is unchanged

##### Example: newer version

- **GIVEN** the ledger was last opened in Japanese, its schema version is one higher than the app supports, and the device language is Traditional Chinese
- **WHEN** the app opens the ledger
- **THEN** the ledger is reported as written by a newer version and every byte of the file is unchanged

#### Scenario: The database file lost its content but photos remain

- **GIVEN** `BuyLedger-shared.db` has 0 bytes and a photo file exists in `OrderPhotos/`
- **WHEN** the app is launched
- **THEN** the database failure screen states that the ledger is damaged, no new ledger is created, and the photo file is unchanged

#### Scenario: The database file is missing but photos remain

- **GIVEN** `BuyLedger-shared.db` does not exist and a photo file exists in `OrderPhotos/`
- **WHEN** the app is launched
- **THEN** the database failure screen states that the ledger is damaged, no new ledger is created, and the photo file is unchanged

#### Scenario: The ledger cannot be opened this time

- **GIVEN** the system cannot open `BuyLedger-shared.db` and does not report corruption
- **WHEN** the app is launched
- **THEN** the database failure screen states that no damage was found, offers the retry above the move, and does not suggest uninstalling the app

#### Scenario: The ledger was written by a newer version

- **GIVEN** the schema version of `BuyLedger-shared.db` is newer than the app supports
- **WHEN** the app is launched
- **THEN** the database failure screen asks the user to install a newer version, offers only the move, does not suggest uninstalling the app, and the database file is unchanged

#### Scenario: Retrying opens the ledger

- **GIVEN** the database failure screen is shown because the ledger could not be opened this time, and the file can be opened again
- **WHEN** the user retries
- **THEN** the app shows the original ledger, and nothing was moved or created

#### Scenario: Retrying fails again

- **GIVEN** the database failure screen is shown because the ledger could not be opened this time
- **WHEN** the user retries and the file still cannot be opened
- **THEN** the screen states that the operation did not finish, announces it to screen readers, and lets the user retry again

#### Scenario: Confirming the move

- **GIVEN** the database failure screen is shown
- **WHEN** the user confirms the move
- **THEN** the database files and the photos are in one dated directory under `files/LedgerMovedAside/`, the SHA-256 of the moved database file is the same as before, and the app shows an empty ledger

#### Scenario: The move is interrupted

- **GIVEN** the user confirmed the move, and the app was terminated either before the ledger directory was moved or after it was moved and before the empty database was created
- **WHEN** the app is launched again
- **THEN** the files are in the recorded target directory, `files/LedgerMovedAside/` holds one dated directory, and the app shows an empty ledger

#### Scenario: The directory could not be moved

- **GIVEN** the ledger could not be opened this time, the user confirmed the move, and the directory could not be renamed
- **WHEN** the user retries and the file still cannot be opened
- **THEN** before the retry the screen states that the next launch continues the move and that a retry keeps the original ledger, and after the retry the record is deleted and the screen no longer states it

#### Scenario: The move finished but its record remains

- **GIVEN** the recorded target directory and a new database file at the original location both exist
- **WHEN** the app is launched
- **THEN** the record is deleted, the new ledger is opened, and nothing is moved again
