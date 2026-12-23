# ledger-dataset-checksum Specification

## Purpose

定義 iOS 與共用模組計算帳本資料集 checksum 的共同規則：正規化序列化的格式、每個實體的鍵、排序、跳脫、逐筆雜湊、控制總額與照片的兩種模式，讓匯入驗證、影子期比對與切換後的反向寫回都能以同一個數字判斷兩邊的資料是否相同，不符時能指出是哪幾筆。不涵蓋比對不符時的處置 (見 `shadow-dual-write`、`legacy-store-import`)，也不涵蓋資料庫結構 (見 `shared-ledger-database`)。

## Requirements

### Requirement: The dataset checksum is the SHA-256 of a canonical serialization

The dataset checksum SHALL be the lowercase hexadecimal SHA-256 of a UTF-8 JSON Lines serialization in which every line is one record whose keys are exactly those listed for its entity in the entity key table, in that order, with no insignificant whitespace, and every line, including the last one, ends with U+000A. Records SHALL be emitted by entity in a fixed order: categories, payment methods, order sources, reconciliation statuses, fee items, campaigns, campaign reminder links, orders. Within an entity, orders and campaigns SHALL be ordered by identifier, reference data by the UTF-8 bytes of the name, and campaign reminder links by campaign identifier, then event identifier, then reminder timestamp. Lists inside a record SHALL keep their stored order. Monetary values SHALL be canonical decimal strings, instants integer epoch milliseconds rounded down to a whole millisecond, absent optional values `null`, and photos their SHA-256 hashes. Strings SHALL escape only `"`, `\` and the characters U+0000 to U+001F, the latter as `\u` followed by four lowercase hexadecimal digits, and SHALL write every other character, including `/` and non-ASCII characters, as UTF-8. Cached currency metadata SHALL NOT be part of the dataset, and neither SHALL the identifiers of order items, because the SwiftData store does not keep them and generates new ones on every read.

#### Scenario: A field value changes

- **GIVEN** a dataset and its checksum
- **WHEN** the charged amount of one order changes from `100` to `100.5`
- **THEN** the overall checksum and the order entity checksum change, and every other entity checksum stays the same

#### Scenario: Records are stored in a different physical order

- **WHEN** the same records are inserted in a different order
- **THEN** the serialization and the checksum are identical

#### Scenario: A note with a tab and a slash

- **GIVEN** an order whose notes are `a/b` followed by a tab character and `c`
- **WHEN** the order line is serialized
- **THEN** the notes value is written as `"a/b\u0009c"`

##### Example: entity key table

| Entity | Keys in order |
| ------ | ------------- |
| category | `name` |
| paymentMethod | `name`, `isCardless`, `isBankTransfer` |
| orderSource | `name`, `fees` (each `feeItemName`, `value`), `acceptedPaymentMethods` (each `paymentMethodName`, `fees`) |
| reconciliationStatus | `name` |
| feeItem | `name`, `calculation`, `rateBase`, `rounding`, `defaultValue`, `appliesToNewOrders` |
| campaign | `id`, `name`, `openDate`, `closeDate`, `status`, `settledDate`, `notes` |
| campaignReminderLink | `campaignId`, `eventIdentifier`, `reminderTimestamp` |
| order | `id`, `customerName`, `customerInitials`, `customerTier`, `status`, `currency`, `date`, `items` (each `name`, `quantity`, `unitPrice`), `itemCost`, `domesticShipping`, `internationalShipping`, `foreignDomesticShipping`, `chargedAmount`, `cardlessDeductionAmount`, `cardlessSupplementAmount`, `orderSource`, `categories`, `paymentMethod`, `notes`, `reconciliationStatus`, `campaignNames`, `paymentReceiptStatus`, `photos`, `mergedSourceIds`, `feeEntries` (each `name`, `calculation`, `rateBase`, `rounding`, `value`, `origin`) |


<!-- @trace
source: 05-shared-ledger-database
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - CLAUDE.md
  - README.md
  - apps/ios/BuyLedger.xcodeproj/project.xcproj
  - apps/ios/BuyLedgerTests/Guards/DatasetSerializationKeysTests.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetEntity.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetLine.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetValue.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetChecksum.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetChecksumTests.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetReport.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/ParityDataset.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParitySubjectProtocol.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenario.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenarioOutcome.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenarioRunner.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Campaigns.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+FeeItems.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Names.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+OrderSources.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Orders.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+PaymentMethods.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/DatasetChecksumParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/RepositoryScenariosParity.swift
  - apps/ios/README.md
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/CoreModule.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckSchemaSnapshots.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/LibraryOwners.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SchemaSnapshots.kt
  - shared/build.gradle.kts
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignReminderLink.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupCatalog.kt
  - shared/data/build.gradle.kts
  - shared/data/src/androidHostTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.android.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/AndroidDriverFactory.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/Sha256.android.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.android.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/CampaignRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/CurrencyMetadataRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DatabaseHandle.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DatabaseHandleResults.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DriverFactory.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LedgerLifecycleApi.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LedgerStorageLocation.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LookupRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LookupRepositoryResults.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationState.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/OrderRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/PersistenceResult.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/Sha256.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetChecksum.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetReport.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetSerialization.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/LedgerDataset.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoFiles.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoInput.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoStore.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/CampaignRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupCatalogReader.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupEditor.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/OrderRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/RecordValues.kt
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/Campaign.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/LedgerOrder.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/Lookup.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/MigrationState.sq
  - shared/data/src/commonMain/sqldelight/databases/1.db
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/MemoryLedger.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TemporaryLedger.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestLedgerOrders.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestLedgerRecords.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestQueries.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DatasetChecksumParity.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityDataset.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryOperation.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryResult.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryScenariosParity.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/NativeDriverFactory.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/NulRejectingDriver.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/Sha256.ios.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.ios.kt
  - shared/data/src/iosTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.ios.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeItemRules.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupCatalogQueries.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupItemAddition.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupItemRename.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupKind.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupManagedKind.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSourceConfigurationRules.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSourceEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderStatusRules.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/TestLookups.kt
  - shared/fixtures/dataset/README.md
  - shared/fixtures/dataset/dataset-checksum.json
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/repository-scenarios.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/LibraryOwnersTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SchemaSnapshotsTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/SuspendingParitySubjectTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/CampaignRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/CurrencyMetadataRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/DatabaseHandleTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/LookupRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/OrderRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/Sha256Test.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetChecksumTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetSerializationKeysTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/photo/PhotoStorageTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/CampaignRecordsTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/LookupRecordsTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/OrderRecordsTest.kt
  - shared/data/src/iosTest/kotlin/com/leoho/buyledger/shared/data/NativeDriverFactoryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/FeeItemRulesTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupCatalogTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupItemRenameTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupKindTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderSourceConfigurationRulesTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderSourceEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderStatusRulesTest.kt
-->

---
### Requirement: The checksum computation reports per-record hashes and control totals

Besides the overall checksum, the computation SHALL report the record count and checksum of each entity, the SHA-256 of every serialized line without its line terminator together with its entity and key, and for each currency the number of orders and the sums of the charged amount and the item cost. Control totals SHALL NOT be part of the checksum.

#### Scenario: Locating a differing order

- **GIVEN** two datasets that differ only in the notes of order `A0002`
- **WHEN** both computations are compared line by line
- **THEN** only the line hash of order `A0002` differs, and the control totals are equal


<!-- @trace
source: 05-shared-ledger-database
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - CLAUDE.md
  - README.md
  - apps/ios/BuyLedger.xcodeproj/project.xcproj
  - apps/ios/BuyLedgerTests/Guards/DatasetSerializationKeysTests.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetEntity.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetLine.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetValue.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetChecksum.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetChecksumTests.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetReport.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/ParityDataset.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParitySubjectProtocol.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenario.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenarioOutcome.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenarioRunner.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Campaigns.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+FeeItems.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Names.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+OrderSources.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Orders.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+PaymentMethods.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/DatasetChecksumParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/RepositoryScenariosParity.swift
  - apps/ios/README.md
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/CoreModule.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckSchemaSnapshots.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/LibraryOwners.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SchemaSnapshots.kt
  - shared/build.gradle.kts
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignReminderLink.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupCatalog.kt
  - shared/data/build.gradle.kts
  - shared/data/src/androidHostTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.android.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/AndroidDriverFactory.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/Sha256.android.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.android.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/CampaignRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/CurrencyMetadataRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DatabaseHandle.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DatabaseHandleResults.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DriverFactory.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LedgerLifecycleApi.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LedgerStorageLocation.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LookupRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LookupRepositoryResults.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationState.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/OrderRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/PersistenceResult.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/Sha256.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetChecksum.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetReport.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetSerialization.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/LedgerDataset.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoFiles.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoInput.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoStore.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/CampaignRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupCatalogReader.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupEditor.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/OrderRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/RecordValues.kt
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/Campaign.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/LedgerOrder.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/Lookup.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/MigrationState.sq
  - shared/data/src/commonMain/sqldelight/databases/1.db
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/MemoryLedger.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TemporaryLedger.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestLedgerOrders.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestLedgerRecords.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestQueries.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DatasetChecksumParity.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityDataset.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryOperation.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryResult.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryScenariosParity.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/NativeDriverFactory.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/NulRejectingDriver.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/Sha256.ios.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.ios.kt
  - shared/data/src/iosTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.ios.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeItemRules.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupCatalogQueries.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupItemAddition.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupItemRename.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupKind.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupManagedKind.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSourceConfigurationRules.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSourceEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderStatusRules.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/TestLookups.kt
  - shared/fixtures/dataset/README.md
  - shared/fixtures/dataset/dataset-checksum.json
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/repository-scenarios.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/LibraryOwnersTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SchemaSnapshotsTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/SuspendingParitySubjectTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/CampaignRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/CurrencyMetadataRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/DatabaseHandleTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/LookupRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/OrderRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/Sha256Test.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetChecksumTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetSerializationKeysTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/photo/PhotoStorageTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/CampaignRecordsTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/LookupRecordsTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/OrderRecordsTest.kt
  - shared/data/src/iosTest/kotlin/com/leoho/buyledger/shared/data/NativeDriverFactoryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/FeeItemRulesTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupCatalogTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupItemRenameTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupKindTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderSourceConfigurationRulesTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderSourceEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderStatusRulesTest.kt
-->

---
### Requirement: Photo hashes are checked against files in a daily mode and recomputed in a verification mode

In the daily mode, the computation SHALL use the recorded photo hashes and SHALL confirm that every referenced file exists with the recorded byte count. In the verification mode, it SHALL read every referenced file and recompute its hash. In both modes a missing file, a size difference or, in the verification mode, a hash difference SHALL be reported as data corruption naming every affected order and hash, and neither the overall checksum nor the order checksum SHALL be produced, while the per-record hashes of the unaffected records SHALL still be reported.

#### Scenario: A damaged photo file

- **GIVEN** a referenced photo file whose bytes were changed outside the app while its size stayed the same
- **WHEN** the checksum is computed in the verification mode
- **THEN** the computation reports data corruption for that order and hash and produces no checksum

#### Scenario: Two missing photo files

- **GIVEN** 10 orders of which two refer to missing photo files
- **WHEN** the checksum is computed in the daily mode
- **THEN** the computation reports both orders with their hashes, produces no overall checksum, and still reports the hashes of the other eight orders


<!-- @trace
source: 05-shared-ledger-database
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - CLAUDE.md
  - README.md
  - apps/ios/BuyLedger.xcodeproj/project.xcproj
  - apps/ios/BuyLedgerTests/Guards/DatasetSerializationKeysTests.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetEntity.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetLine.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetValue.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetChecksum.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetChecksumTests.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetReport.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/ParityDataset.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParitySubjectProtocol.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenario.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenarioOutcome.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenarioRunner.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Campaigns.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+FeeItems.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Names.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+OrderSources.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Orders.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+PaymentMethods.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/DatasetChecksumParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/RepositoryScenariosParity.swift
  - apps/ios/README.md
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/CoreModule.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckSchemaSnapshots.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/LibraryOwners.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SchemaSnapshots.kt
  - shared/build.gradle.kts
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignReminderLink.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupCatalog.kt
  - shared/data/build.gradle.kts
  - shared/data/src/androidHostTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.android.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/AndroidDriverFactory.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/Sha256.android.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.android.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/CampaignRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/CurrencyMetadataRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DatabaseHandle.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DatabaseHandleResults.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DriverFactory.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LedgerLifecycleApi.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LedgerStorageLocation.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LookupRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LookupRepositoryResults.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationState.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/OrderRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/PersistenceResult.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/Sha256.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetChecksum.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetReport.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetSerialization.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/LedgerDataset.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoFiles.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoInput.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoStore.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/CampaignRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupCatalogReader.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupEditor.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/OrderRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/RecordValues.kt
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/Campaign.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/LedgerOrder.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/Lookup.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/MigrationState.sq
  - shared/data/src/commonMain/sqldelight/databases/1.db
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/MemoryLedger.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TemporaryLedger.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestLedgerOrders.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestLedgerRecords.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestQueries.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DatasetChecksumParity.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityDataset.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryOperation.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryResult.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryScenariosParity.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/NativeDriverFactory.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/NulRejectingDriver.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/Sha256.ios.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.ios.kt
  - shared/data/src/iosTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.ios.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeItemRules.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupCatalogQueries.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupItemAddition.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupItemRename.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupKind.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupManagedKind.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSourceConfigurationRules.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSourceEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderStatusRules.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/TestLookups.kt
  - shared/fixtures/dataset/README.md
  - shared/fixtures/dataset/dataset-checksum.json
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/repository-scenarios.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/LibraryOwnersTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SchemaSnapshotsTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/SuspendingParitySubjectTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/CampaignRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/CurrencyMetadataRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/DatabaseHandleTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/LookupRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/OrderRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/Sha256Test.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetChecksumTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetSerializationKeysTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/photo/PhotoStorageTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/CampaignRecordsTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/LookupRecordsTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/OrderRecordsTest.kt
  - shared/data/src/iosTest/kotlin/com/leoho/buyledger/shared/data/NativeDriverFactoryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/FeeItemRulesTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupCatalogTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupItemRenameTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupKindTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderSourceConfigurationRulesTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderSourceEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderStatusRulesTest.kt
-->

---
### Requirement: Serialized keys match the stored attributes

Each implementation SHALL have a guard test that fails when the set of keys it serializes for an entity differs from the stored attributes of that entity, including the attributes of embedded values, so that an attribute added to the store without being added to the serialization fails the build. Attributes left out on purpose SHALL be listed in the guard test with the reason.

#### Scenario: An attribute is added to the order record

- **WHEN** a stored attribute is added to the SwiftData order record without a matching key in the serialization
- **THEN** the Swift guard test fails and names the attribute


<!-- @trace
source: 05-shared-ledger-database
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - CLAUDE.md
  - README.md
  - apps/ios/BuyLedger.xcodeproj/project.xcproj
  - apps/ios/BuyLedgerTests/Guards/DatasetSerializationKeysTests.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetEntity.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetLine.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetValue.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetChecksum.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetChecksumTests.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetReport.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/ParityDataset.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParitySubjectProtocol.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenario.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenarioOutcome.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenarioRunner.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Campaigns.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+FeeItems.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Names.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+OrderSources.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Orders.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+PaymentMethods.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/DatasetChecksumParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/RepositoryScenariosParity.swift
  - apps/ios/README.md
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/CoreModule.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckSchemaSnapshots.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/LibraryOwners.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SchemaSnapshots.kt
  - shared/build.gradle.kts
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignReminderLink.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupCatalog.kt
  - shared/data/build.gradle.kts
  - shared/data/src/androidHostTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.android.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/AndroidDriverFactory.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/Sha256.android.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.android.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/CampaignRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/CurrencyMetadataRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DatabaseHandle.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DatabaseHandleResults.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DriverFactory.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LedgerLifecycleApi.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LedgerStorageLocation.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LookupRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LookupRepositoryResults.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationState.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/OrderRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/PersistenceResult.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/Sha256.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetChecksum.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetReport.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetSerialization.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/LedgerDataset.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoFiles.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoInput.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoStore.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/CampaignRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupCatalogReader.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupEditor.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/OrderRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/RecordValues.kt
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/Campaign.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/LedgerOrder.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/Lookup.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/MigrationState.sq
  - shared/data/src/commonMain/sqldelight/databases/1.db
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/MemoryLedger.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TemporaryLedger.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestLedgerOrders.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestLedgerRecords.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestQueries.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DatasetChecksumParity.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityDataset.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryOperation.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryResult.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryScenariosParity.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/NativeDriverFactory.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/NulRejectingDriver.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/Sha256.ios.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.ios.kt
  - shared/data/src/iosTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.ios.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeItemRules.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupCatalogQueries.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupItemAddition.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupItemRename.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupKind.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupManagedKind.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSourceConfigurationRules.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSourceEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderStatusRules.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/TestLookups.kt
  - shared/fixtures/dataset/README.md
  - shared/fixtures/dataset/dataset-checksum.json
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/repository-scenarios.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/LibraryOwnersTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SchemaSnapshotsTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/SuspendingParitySubjectTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/CampaignRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/CurrencyMetadataRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/DatabaseHandleTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/LookupRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/OrderRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/Sha256Test.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetChecksumTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetSerializationKeysTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/photo/PhotoStorageTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/CampaignRecordsTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/LookupRecordsTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/OrderRecordsTest.kt
  - shared/data/src/iosTest/kotlin/com/leoho/buyledger/shared/data/NativeDriverFactoryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/FeeItemRulesTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupCatalogTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupItemRenameTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupKindTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderSourceConfigurationRulesTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderSourceEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderStatusRulesTest.kt
-->

---
### Requirement: Every implementation reproduces the golden vectors

The repository SHALL keep golden vectors under `shared/fixtures/dataset/`, each with an input dataset, its full serialization, its checksum, its line hashes and its control totals. Every implementation of the dataset checksum, in Kotlin and in Swift, SHALL produce exactly the recorded output for every vector, and a change to the serialization rules SHALL update the vectors and all implementations in the same pull request.

#### Scenario: The Kotlin implementation on both targets

- **WHEN** the Kotlin checksum tests run on the Android host target and on the `iosSimulatorArm64` target
- **THEN** every golden vector produces the recorded serialization byte for byte and the recorded checksum

#### Scenario: The Swift implementation

- **WHEN** the Swift checksum tests run on the iOS simulator
- **THEN** every golden vector produces the recorded serialization byte for byte, the recorded checksum and the recorded line hashes

#### Scenario: A vector containing non-ASCII text

- **GIVEN** a vector with a customer name and a category name in Traditional Chinese
- **WHEN** the checksum is computed
- **THEN** the serialization encodes the names as UTF-8 without escaping and the checksum matches the recorded value

<!-- @trace
source: 05-shared-ledger-database
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - CLAUDE.md
  - README.md
  - apps/ios/BuyLedger.xcodeproj/project.xcproj
  - apps/ios/BuyLedgerTests/Guards/DatasetSerializationKeysTests.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetEntity.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetLine.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetValue.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetChecksum.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetChecksumTests.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetReport.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/ParityDataset.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParitySubjectProtocol.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenario.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenarioOutcome.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenarioRunner.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Campaigns.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+FeeItems.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Names.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+OrderSources.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+Orders.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenariosParity+PaymentMethods.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/DatasetChecksumParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/RepositoryScenariosParity.swift
  - apps/ios/README.md
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/CoreModule.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckSchemaSnapshots.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/LibraryOwners.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SchemaSnapshots.kt
  - shared/build.gradle.kts
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignReminderLink.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupCatalog.kt
  - shared/data/build.gradle.kts
  - shared/data/src/androidHostTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.android.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/AndroidDriverFactory.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/Sha256.android.kt
  - shared/data/src/androidMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.android.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/CampaignRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/CurrencyMetadataRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DatabaseHandle.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DatabaseHandleResults.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DriverFactory.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LedgerLifecycleApi.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LedgerStorageLocation.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LookupRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LookupRepositoryResults.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationState.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/OrderRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/PersistenceResult.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/Sha256.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetChecksum.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetReport.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetSerialization.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/LedgerDataset.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoFiles.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoInput.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PhotoStore.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/CampaignRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupCatalogReader.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupEditor.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/LookupRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/OrderRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/records/RecordValues.kt
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/Campaign.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/LedgerOrder.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/Lookup.sq
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/MigrationState.sq
  - shared/data/src/commonMain/sqldelight/databases/1.db
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/MemoryLedger.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TemporaryLedger.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestLedgerOrders.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestLedgerRecords.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/TestQueries.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DatasetChecksumParity.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityDataset.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryOperation.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryResult.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RepositoryScenariosParity.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/NativeDriverFactory.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/NulRejectingDriver.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/Sha256.ios.kt
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/photo/PlatformFiles.ios.kt
  - shared/data/src/iosTest/kotlin/com/leoho/buyledger/shared/data/TestDriverFactories.ios.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeItemRules.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupCatalogQueries.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupItemAddition.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupItemRename.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupKind.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LookupManagedKind.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSourceConfigurationRules.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSourceEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderStatusRules.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/TestLookups.kt
  - shared/fixtures/dataset/README.md
  - shared/fixtures/dataset/dataset-checksum.json
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/repository-scenarios.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/LibraryOwnersTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SchemaSnapshotsTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/SuspendingParitySubjectTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/CampaignRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/CurrencyMetadataRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/DatabaseHandleTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/LookupRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/OrderRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/Sha256Test.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetChecksumTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/checksum/DatasetSerializationKeysTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/photo/PhotoStorageTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/CampaignRecordsTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/LookupRecordsTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/records/OrderRecordsTest.kt
  - shared/data/src/iosTest/kotlin/com/leoho/buyledger/shared/data/NativeDriverFactoryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/FeeItemRulesTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupCatalogTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupItemRenameTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/LookupKindTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderSourceConfigurationRulesTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderSourceEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderStatusRulesTest.kt
-->