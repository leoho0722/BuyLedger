## Purpose

定義跨平台共用帳本資料庫 `BuyLedger-shared.db` 的結構、照片檔案的存放與跨平台傳遞方式、遷移狀態表、Kotlin repository 的寫入語意、過期內容的處理，以及資料變更如何通知讀取端。不涵蓋舊 SwiftData 資料的匯入 (見 `legacy-store-import`)、寫入的先後順序 (見 `primary-store-switch`)，也不涵蓋資料集 checksum 的計算規則 (見 `ledger-dataset-checksum`)。

## MODIFIED Requirements

### Requirement: Reading a photo whose file is missing fails without partial results

When a photo row exists but its file is missing or its size differs from the recorded byte count, reading the file of that photo SHALL fail with a data corruption failure that names the order identifier and the hash. Reading the photo list of that order SHALL return every row, SHALL mark each row whose file is missing, and SHALL NOT omit any row. A write that reuses a photo by its hash while a row references that hash SHALL keep the recorded hash and byte count and SHALL NOT require the file. A write that reuses a hash that no row references and whose file is missing SHALL fail with the same failure and SHALL NOT write any row. The photo cleanup SHALL delete only photo files that no row references and SHALL NOT delete photo rows.

#### Scenario: One of two photo files was deleted

- **GIVEN** an order with two photos whose second file was deleted outside the app
- **WHEN** the photos of the order are read
- **THEN** the list has both rows, only the second is marked missing, and reading the second file fails naming the order and the missing hash

#### Scenario: After a restore without photo files

- **GIVEN** a database with one order that has two photos and an empty photo directory
- **WHEN** the database is opened, the photo cleanup runs and the order photos are read
- **THEN** both photo rows still exist, and both are marked missing

#### Scenario: Changing the status of an order with a missing photo

- **GIVEN** an order whose photo file is missing
- **WHEN** its status is changed
- **THEN** the photo row is unchanged and is still marked missing

#### Scenario: Adding a photo to an order with a missing photo

- **GIVEN** an order with one photo whose file is missing
- **WHEN** the order is saved with that photo and one new photo
- **THEN** the order has both photo rows, the first one is still marked missing with the same hash and byte count, and the second file exists

#### Scenario: Merging an order with a missing photo

- **GIVEN** two orders to be merged, one of which has a photo whose file is missing, and that photo is kept
- **WHEN** the orders are merged
- **THEN** the merged order has the photo row, marked missing, and the merge is not rejected

### Requirement: One handle owns the database connection and can be closed and reopened

The data module SHALL own the database connection in one handle, and every repository SHALL obtain the connection from that handle for each operation and SHALL NOT keep it. Opening SHALL be split into two operations: opening an existing database, which SHALL decide by the existence of the file and by the schema version stored in it before the ledger database is opened, SHALL report a missing file as missing without creating any file, SHALL report a file in which no schema was ever created as missing without creating a table, except that it SHALL report both as lost content when photo files exist or when the file is missing or empty while its write-ahead log has content, SHALL NOT open an empty file, and SHALL report a file that cannot be read or that has a newer schema version as a value; and creating a new database, which SHALL refuse when a file that has a schema or cannot be read exists, SHALL complete a file in which no schema was created, and SHALL be available only to code that opts in to the ledger lifecycle operations. The result for a file that cannot be read SHALL state whether SQLite reported the file as damaged or the file was only not opened this time, and the integrity check SHALL distinguish a check that found damage from a check that did not complete. Both operations SHALL report success only after a query on the database has succeeded. Closing the handle SHALL wait for running operations; while it is closed, repository operations SHALL return an unavailable failure as a value. After the handle is opened again, existing repository instances SHALL use the new connection. No failure while opening or checking a damaged file SHALL terminate the process.

#### Scenario: Opening a missing database

- **GIVEN** a location without a database file
- **WHEN** an existing database is opened there
- **THEN** the result is missing and no file or directory was created

#### Scenario: The directory is moved while the app runs

- **GIVEN** an open database with one order and an order repository that has already been used
- **WHEN** the handle is closed, the database directory is renamed, a new database is created at the original location, and the same repository instance saves another order
- **THEN** the new order is in the new database and the renamed database still contains only the first order

#### Scenario: Opening a truncated file

- **GIVEN** a database file that was truncated
- **WHEN** an existing database is opened there
- **THEN** the result reports an unreadable database and the process continues

#### Scenario: Creation was interrupted

- **GIVEN** a database file of 0 bytes
- **WHEN** an existing database is opened there, and a new database is then created there
- **THEN** the first result is missing and no ledger table was created by it, and the creation succeeds

#### Scenario: The database was written by a newer version

- **GIVEN** a database file whose schema version is higher than the version of this build
- **WHEN** an existing database is opened there
- **THEN** the result reports a newer schema and the file is not migrated

#### Scenario: The app was terminated while the database was open

- **GIVEN** a database file and its write-ahead log with 50 orders, copied while the connection was open
- **WHEN** an existing database is opened at the location of the copy
- **THEN** all 50 orders are read

#### Scenario: The database file lost its content

- **GIVEN** a database file of 0 bytes and a photo file in the photo directory
- **WHEN** an existing database is opened there
- **THEN** the result reports lost content, and the database file and the photo file are unchanged

#### Scenario: The database file is missing but photos remain

- **GIVEN** no database file and a photo file in the photo directory
- **WHEN** an existing database is opened there
- **THEN** the result reports lost content, no database file is created, and the photo file is unchanged

#### Scenario: The system cannot open the file

- **GIVEN** a database location that the system cannot open as a file
- **WHEN** an existing database is opened there
- **THEN** the result reports an unreadable database that was not opened this time, and does not report damage

#### Scenario: The integrity check does not complete

- **GIVEN** an open database whose integrity check fails with an error that is not corruption
- **WHEN** the integrity check runs
- **THEN** the result is not completed, and it differs from the result for a damaged file
