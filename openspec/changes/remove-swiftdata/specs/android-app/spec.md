## MODIFIED Requirements

### Requirement: Both platforms start the shared modules from one module list

The shared modules SHALL be registered for dependency injection through the one entry point of the bridge module, which combines the shared module list with the platform bindings it is given. The iOS entry point and the Android application SHALL both call that entry point and SHALL add only their own platform bindings to it. The Android application SHALL NOT register the iOS-only modules. The Android app SHALL create every shared store through the bridge module, so that the dependencies of a store are listed in one place for both platforms. Every platform capability that the shared modules depend on SHALL have a working Android binding, and no binding that only reports its capability as unavailable SHALL remain in the Android app. The bridge module SHALL require every platform capability from the Android app, so that an app that leaves one out does not compile.

#### Scenario: Verifying the Android graph

- **WHEN** the unit test of the bridge module starts the shared modules with the production Android platform module and creates each shared store once
- **THEN** every store is created, and leaving out the registration of one platform capability makes the test fail and names the missing type

#### Scenario: A platform capability is not supplied

- **WHEN** the Android app builds its platform bindings without one of the platform capabilities
- **THEN** the app does not compile

#### Scenario: Creating every store with the production bindings

- **WHEN** an instrumented test creates each shared store once from an isolated environment that uses the production Android platform bindings, and closes it
- **THEN** every store is created

#### Scenario: No temporary binding remains

- **WHEN** the Android app sources are searched for the package of the temporary unavailable bindings
- **THEN** the package does not exist

#### Scenario: The iOS entry point

- **WHEN** the iOS simulator test starts the shared modules and resolves every accessor
- **THEN** every accessor resolves

---
### Requirement: Android keeps the ledger in app-private storage

The Android app SHALL store the shared database as `BuyLedger-shared.db` in the directory `BuyLedger-shared/` under the app's files directory and the order photos in `OrderPhotos/` inside that directory. That directory SHALL hold nothing that does not belong to the ledger, so that moving it aside moves the whole ledger and nothing else. The Android app SHALL start from an empty ledger and SHALL NOT read data from any other app or from shared storage. The database SHALL be opened by the launch preparation and SHALL NOT be opened when the application process starts.

#### Scenario: First launch on a new device

- **WHEN** the Android app is launched for the first time
- **THEN** `files/BuyLedger-shared/BuyLedger-shared.db` is created in the app's private storage, the ledger contains no orders, and the launch preparation reports that the ledger is available

---
### Requirement: A corrupted ledger database is never deleted automatically

On launch, the Android app SHALL open an existing shared database without creating one and SHALL run a quick integrity check before the normal interface appears. When a ledger exists and its database is not usable, the app SHALL keep the database files and the photos unchanged and SHALL show the database failure screen instead of an empty ledger. The app SHALL find out that the ledger is not usable before it opens a connection through which the system writes to the file, because the system records the device language in the database file when that language differs from the recorded one.

The app SHALL treat the ledger as damaged when SQLite reports that the file is corrupted or is not a database, when the quick integrity check completes and does not pass, when the database file is missing or has no schema while photo files exist, or when the database file is missing or empty while its write-ahead log has content. A file whose schema version is newer than the app supports SHALL NOT be treated as damaged. When the schema version is older than the app supports, the integrity check passed and the upgrade does not complete, the app SHALL treat the ledger as not upgraded, and SHALL NOT treat it as damaged. The app SHALL treat every other failure to open the file or to complete the check, such as missing storage space, a read or write error or a locked file, as a ledger that cannot be opened this time. When a database file is missing or has no schema and matches none of these conditions, the app SHALL treat the ledger as lost if it recorded that a ledger was opened before and the user has not confirmed to start with an empty ledger, and SHALL NOT create a database; otherwise this is a first launch or an interrupted creation, and the app SHALL create an empty ledger. The app SHALL record that a ledger was opened before it reports that the ledger can be used, in a file that is not part of the device backup or transfer and whose existence alone is the record, and SHALL report the ledger as usable even when that record cannot be written.

When the ledger is damaged, the screen SHALL state that the ledger needs the attention of the user, that some of its contents may be incomplete and that all existing files stay on the device, and SHALL offer a retry as the first option. When the ledger is lost, the screen SHALL state that the ledger is missing and SHALL offer only to start with an empty ledger after a confirmation, which SHALL state only that the app starts with an empty ledger. When the ledger cannot be opened this time, the screen SHALL state that the ledger could not be opened this time and that the files of the ledger and the photos are still on the device, SHALL NOT state that the ledger is damaged, SHALL ask the user to free storage space when it still cannot be opened, and SHALL offer a retry as the first option. When the upgrade did not complete, the screen SHALL state that the update of the ledger did not complete and that the files of the ledger and the photos are still on the device, SHALL NOT state that the ledger is damaged, SHALL ask the user to check the storage space, and SHALL offer only a retry. All texts of this screen SHALL be the same as on iOS. When the schema version is newer than the app supports, the screen SHALL ask the user to install a newer version of the app and SHALL offer no retry. The screen SHALL NOT suggest uninstalling the app and SHALL NOT mention the system backup, because the app cannot tell what that backup contains. When a retry fails for the same reason or a move does not complete, the screen SHALL state the actual reason and that the operation did not finish, and SHALL announce that statement to screen readers each time. When a confirmed move did not move the directory, that statement SHALL also say that the next launch continues the move and, when a retry is offered, that the retry keeps the original ledger.

Except when the upgrade did not complete or the ledger is missing, the screen SHALL offer below the retry, when it is offered, a user-confirmed move of the whole ledger directory, with the database files and the photos, to a dated directory under `LedgerMovedAside/` in the app's files directory, after which the app starts with an empty ledger; the confirmation SHALL state that the original files and photos stay on the device and are not deleted, that the original orders do not appear in the new ledger, and that they cannot be brought back in the app. The move SHALL NOT open or read the database that is moved. The app SHALL record the target of the move and the reason before it moves anything, and when the move is interrupted, the next launch SHALL complete it with the same target before it opens a database. When the recorded target and a database file at the original location both exist, the move is complete, and the app SHALL delete the record and SHALL open the ledger as usual, even when the record cannot be deleted. When the user retries before a recorded move has moved the directory, the app SHALL cancel the move by deleting the record, and SHALL NOT open the ledger when the record cannot be deleted or its deletion was not written to the storage device. The app SHALL NOT delete the moved files. When the ledger is missing, with or without its directory, the app SHALL NOT record a target after the confirmation, and SHALL create an empty ledger without creating a moved directory. Confirming a move or a start with an empty ledger SHALL be recorded before anything is moved or created, and SHALL stay in effect while a move is recorded and until a ledger is reported as usable; while it is in effect, a missing database SHALL be created without asking again. Cancelling a recorded move SHALL also withdraw it. When it cannot be recorded, nothing SHALL be moved or created, and the screen SHALL state that the action did not finish.

The app SHALL count the launches in a row that ended after the app began to open an existing database file and before it reported whether the ledger can be used, which includes the upgrade, the integrity check and the cleanup of photos. The app SHALL write the count before it opens the ledger. When no database file exists, the app SHALL NOT count the launch and SHALL NOT apply this limit. After three such launches, the app SHALL NOT open the ledger by itself and SHALL show the database failure screen, which SHALL state that the app was interrupted while it opened the ledger and SHALL offer a retry above the move. A retry SHALL count as well and SHALL open the ledger once more. Reporting whether the ledger can be used, with any result, and a completed move SHALL reset the count; the count SHALL be reset before or together with the record of that move. When the count cannot be read or written, the app SHALL open the ledger as usual. An unfinished move SHALL be completed first, whatever the count is. The count SHALL NOT be part of the device backup.

#### Scenario: Launching with a corrupted database file

- **GIVEN** the header of `BuyLedger-shared.db` was overwritten
- **WHEN** the app is launched
- **THEN** the database failure screen states that the ledger needs attention and may be incomplete and the SHA-256 of the database file is unchanged

#### Scenario: Launching with a damaged page

- **GIVEN** the header of `BuyLedger-shared.db` is intact and the quick integrity check does not pass
- **WHEN** the app is launched
- **THEN** the database failure screen is shown before any order list or customer list appears, and it offers the retry above the move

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
- **THEN** the database failure screen states that the ledger needs attention and may be incomplete, no new ledger is created, and the photo file is unchanged

#### Scenario: The database file is missing but photos remain

- **GIVEN** `BuyLedger-shared.db` does not exist and a photo file exists in `OrderPhotos/`
- **WHEN** the app is launched
- **THEN** the database failure screen states that the ledger needs attention and may be incomplete, no new ledger is created, and the photo file is unchanged

#### Scenario: The ledger cannot be opened this time

- **GIVEN** the system cannot open `BuyLedger-shared.db` and does not report corruption
- **WHEN** the app is launched
- **THEN** the database failure screen states that the ledger could not be opened this time without calling it damaged, offers the retry above the move, and does not suggest uninstalling the app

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

#### Scenario: The upgrade does not complete

- **GIVEN** a ledger of schema version 1 whose upgrade fails with an error that is not corruption
- **WHEN** the app is launched
- **THEN** the database failure screen states that the update of the ledger did not complete without calling it damaged, offers only a retry, and the database file still has schema version 1

#### Scenario: Three interrupted launches

- **GIVEN** three launches in a row ended while the ledger was being opened
- **WHEN** the app is launched again
- **THEN** the ledger is not opened, the database failure screen states that the app was interrupted while it opened the ledger and offers the retry above the move, and no file of the ledger has changed

#### Scenario: Retrying after three interrupted launches

- **GIVEN** the database failure screen is shown because of three interrupted launches, and the ledger is usable
- **WHEN** the user retries
- **THEN** the app shows the original ledger, and the next launch opens the ledger without asking

#### Scenario: The count cannot be written

- **GIVEN** a usable ledger and a count file that cannot be written
- **WHEN** the app is launched
- **THEN** the normal interface appears with the ledger

#### Scenario: A move is unfinished after three interrupted launches

- **GIVEN** a count of three and a recorded move that was interrupted
- **WHEN** the app is launched
- **THEN** the move is completed with the recorded target, and the app shows an empty ledger

#### Scenario: The move finished but the count remains

- **GIVEN** a count of three, and the recorded target directory and a new database file at the original location both exist
- **WHEN** the app is launched
- **THEN** the new ledger is opened without asking

#### Scenario: No ledger exists

- **GIVEN** a count of three, no record that a ledger was opened before, no database file and no photo file
- **WHEN** the app is launched
- **THEN** an empty ledger is created

#### Scenario: The ledger disappears after it was used

- **GIVEN** a ledger was opened before, and the ledger directory no longer exists
- **WHEN** the app is launched twice and the user chooses no action
- **THEN** the database failure screen states both times that the ledger is missing, and no database is created

#### Scenario: The empty ledger is not created completely after the confirmation

- **GIVEN** the user confirmed a move, or to start with an empty ledger, and creating the database failed and left an empty file
- **WHEN** the user retries, or launches the app again
- **THEN** the empty ledger is created without stating that the ledger is missing and without another confirmation

#### Scenario: Starting again when no ledger directory exists

- **GIVEN** the database failure screen for a missing ledger, and no ledger directory
- **WHEN** the user confirms to start with an empty ledger, adds an order and launches the app again
- **THEN** the ledger with that order is shown, and `files/LedgerMovedAside/` has no new directory
