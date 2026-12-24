# shared-ledger-database Specification

## Purpose

定義跨平台共用帳本資料庫 `BuyLedger-shared.db` 的結構、照片檔案的存放與跨平台傳遞方式、遷移狀態表，以及 Kotlin repository 必須與 iOS 現行 Service 一致的寫入語意。不涵蓋舊 SwiftData 資料的匯入 (見 `legacy-store-import`)，也不涵蓋資料集 checksum 的計算規則 (見 `ledger-dataset-checksum`)。

## Requirements

### Requirement: The shared database represents every ledger record without loss

The shared database SHALL store every order, category, payment method, order source with its fee values and accepted payment methods, reconciliation status, campaign, campaign reminder link and fee item that the SwiftData V19 schema can hold, provided that order identifiers, campaign identifiers and the names of the other reference data are unique, so that every value written can be read back equal field by field, including the order of items, fee entries, categories, campaigns, merged source identifiers and photos within an order. The identifier of an order item, which SwiftData does not store, SHALL be kept as it was written. Text containing U+0000 SHALL be refused with a save failure instead of being truncated. Monetary values, rates and ratios SHALL be stored as canonical decimal strings, instants as integer milliseconds since the Unix epoch, and enumerations as the raw value strings of the Swift implementation. Tables and columns SHALL use CamelCase names. Campaign reminder links SHALL have no uniqueness constraint, as in SwiftData.

#### Scenario: Writing and reading back an order

- **GIVEN** an order with three items, two fee entries, two categories, two campaigns, two merged source identifiers and two photos
- **WHEN** the order is saved and read back through the order repository
- **THEN** every field equals the saved value and every list keeps its order

#### Scenario: A stored amount that cannot be parsed

- **GIVEN** an order whose stored charged amount is the text `abc`
- **WHEN** the orders are fetched
- **THEN** the repository returns a data corruption failure that names the order identifier instead of substituting zero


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
### Requirement: Orders reference reference data by name

Orders SHALL reference categories, payment methods, order sources, reconciliation statuses, campaigns and fee items by name, without foreign keys to those tables, so that an order referring to a name that no longer exists is stored as it is. The child rows of an order SHALL reference the order through a foreign key with cascading deletion. Order identifiers, campaign identifiers, and the names of categories, payment methods, order sources, reconciliation statuses and fee items SHALL be unique by exact comparison, which is stricter than SwiftData V19, where no uniqueness is declared; campaigns SHALL be identified by their identifier, and the database SHALL NOT enforce unique campaign names, because campaigns that shared a name before the uniqueness rule of `campaign-management` SHALL remain readable and editable. Rejecting a new duplicate campaign name SHALL stay with the caller that saves the campaign.

#### Scenario: An order refers to a missing category

- **GIVEN** no category named `Item 9` exists
- **WHEN** an order with the category `Item 9` is saved
- **THEN** the save succeeds and the order reads back with the category `Item 9`

#### Scenario: Removing an order

- **WHEN** an order with items, fee entries and photos is removed
- **THEN** none of its child rows remain


<!-- @trace
source: 06-legacy-store-import
updated: 2026-12-24
code:
  - .github/workflows/ci.yml
  - README.md
  - apps/ios/BuyLedger/App/AppLaunchConfigurator.swift
  - apps/ios/BuyLedger/App/BuyLedgerApp.swift
  - apps/ios/BuyLedger/App/Migration/MigrationAssembly.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestHarness.swift
  - apps/ios/BuyLedger/App/Testing/Configuration/BLUITestConfiguration.swift
  - apps/ios/BuyLedger/App/Testing/Configuration/BLUITestMigration.swift
  - apps/ios/BuyLedger/App/Testing/Overrides/DependencyValues+BLUITestOverrides.swift
  - apps/ios/BuyLedger/Core/Extensions/String+Extensions.swift
  - apps/ios/BuyLedger/Core/Extensions/URL+Extensions.swift
  - apps/ios/BuyLedger/Core/Migration/Backup/MigrationBackupError.swift
  - apps/ios/BuyLedger/Core/Migration/Backup/MigrationBackupPurpose.swift
  - apps/ios/BuyLedger/Core/Migration/Backup/MigrationColdBackup.swift
  - apps/ios/BuyLedger/Core/Migration/Backup/SQLiteConnection.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/CanonicalDecimal.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/CanonicalDecimalError.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/Data+SHA256.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/DatasetEntity.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/DatasetLine.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/DatasetValue.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/EpochMilliseconds.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/LedgerDatasetChecksum.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/LedgerDatasetReport.swift
  - apps/ios/BuyLedger/Core/Migration/Engine/MigrationAttentionReason.swift
  - apps/ios/BuyLedger/Core/Migration/Engine/MigrationEngine.swift
  - apps/ios/BuyLedger/Core/Migration/Engine/MigrationMode.swift
  - apps/ios/BuyLedger/Core/Migration/Engine/MigrationOperations.swift
  - apps/ios/BuyLedger/Core/Migration/Engine/MigrationRequest.swift
  - apps/ios/BuyLedger/Core/Migration/FormatStyle+MigrationTimestamp.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyImportOutcome.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyImportResult.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyLedgerExporter.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyLedgerFinding.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyLedgerScanner.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyNameScanner.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyRecordConverter.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyRecordScanner.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyStoreFile.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyStoreImporter.swift
  - apps/ios/BuyLedger/Core/Migration/Import/MigrationImportSummary.swift
  - apps/ios/BuyLedger/Core/Migration/Ledger/MigrationIssue.swift
  - apps/ios/BuyLedger/Core/Migration/Ledger/SharedLedger.swift
  - apps/ios/BuyLedger/Core/Migration/Ledger/SharedLedgerAccess.swift
  - apps/ios/BuyLedger/Core/Migration/Ledger/SharedLedgerStatus.swift
  - apps/ios/BuyLedger/Core/Migration/MigrationFileLocations.swift
  - apps/ios/BuyLedger/Core/Migration/Service/MigrationReport.swift
  - apps/ios/BuyLedger/Core/Migration/Service/MigrationReporter.swift
  - apps/ios/BuyLedger/Core/Migration/Service/MigrationService.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyCampaign.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyFeeItem.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyLedgerSnapshot.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyOrder.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyOrderSource.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyPaymentMethod.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyReminderLink.swift
  - apps/ios/BuyLedger/Core/Migration/State/MigrationPrimaryStore.swift
  - apps/ios/BuyLedger/Core/Migration/State/MigrationSequences.swift
  - apps/ios/BuyLedger/Core/Migration/State/MigrationState.swift
  - apps/ios/BuyLedger/Core/Migration/State/MigrationStateError.swift
  - apps/ios/BuyLedger/Core/Migration/State/MigrationStateStore.swift
  - apps/ios/BuyLedger/Core/Migration/State/SharedDatabaseMarkers.swift
  - apps/ios/BuyLedger/Core/SharedBridge/KotlinReference.swift
  - apps/ios/BuyLedger/Core/SharedBridge/SharedNamespaces.swift
  - apps/ios/BuyLedger/Core/Telemetry/TelemetryService.swift
  - apps/ios/BuyLedger/Features/App/Presentation/Root/RootFeature.swift
  - apps/ios/BuyLedger/Features/App/Presentation/Root/RootView.swift
  - apps/ios/BuyLedger/Features/App/Presentation/RootLaunch/RootLaunchFeature.swift
  - apps/ios/BuyLedger/Features/App/Presentation/RootLaunch/RootLaunchOperations.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/MigrationCountRow.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/MigrationIssueKind.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/MigrationIssueRow.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/MigrationModeStyle.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/MigrationStatusFeature.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/MigrationStatusView.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/Root/SettingsFeature.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/Root/SettingsView.swift
  - apps/ios/BuyLedger/Resources/Localizable.xcstrings
  - apps/ios/BuyLedger/Resources/PrivacyInfo.xcprivacy
  - apps/ios/BuyLedgerAccessibilityIDs/BLAccessibilityID+More.swift
  - apps/ios/BuyLedgerTests/App/Migration/MigrationAssemblyTests.swift
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestConfigurationTests.swift
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestHarnessMigrationTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Backup/MigrationColdBackupTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Checksum/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Checksum/EpochMillisecondsTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationEngineModeStreamTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationEngineProbe.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationEngineTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationImportFlowTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationModeTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationMoveAsideTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationOperations+TestSupport.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationPreconditionTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Import/LegacyDatabaseSpy.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Import/LegacyImportOutcomeTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Import/LegacyLedgerExporterTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Import/LegacyLedgerScannerTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Import/LegacyStoreFileTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Import/MigrationImportSummaryTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Ledger/SharedLedgerAccessTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/MigrationFileLocationsTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/MigrationTestDevice.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Snapshot/LegacyLedgerSnapshotTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/State/MigrationStateStoreEstablishTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/State/MigrationStateStoreReadTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/State/MigrationStateStoreSequenceTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/State/MigrationStateStoreTestSupport.swift
  - apps/ios/BuyLedgerTests/Core/Migration/State/MigrationStateStoreUpdateTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureCampaignLoadingTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureCurrencyCodesTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureForegroundTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLoadRequestsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootLaunchFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Settings/MigrationStatus/MigrationIssueKindTests.swift
  - apps/ios/BuyLedgerTests/Features/Settings/MigrationStatus/MigrationStatusFeatureTests.swift
  - apps/ios/BuyLedgerTests/Fixtures/LegacyLedgerSnapshot+Fixture.swift
  - apps/ios/BuyLedgerTests/Guards/DatasetSerializationKeysTests.swift
  - apps/ios/BuyLedgerTests/Guards/PrivacyManifestTests.swift
  - apps/ios/BuyLedgerTests/Guards/UncheckedSendableScanTests.swift
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimal+Parity.swift
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimal.swift
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalError.swift
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/Data+SHA256.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetEntity+Parity.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetEntity.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetLine.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetValue.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetChecksum.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetReport.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LegacyLedgerSnapshot+PhotoHashes.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LegacyOrder+PhotoHashes.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/ParityDatasetReport.swift
  - apps/ios/BuyLedgerTests/Parity/EpochMilliseconds+Parity.swift
  - apps/ios/BuyLedgerTests/Parity/EpochMilliseconds.swift
  - apps/ios/BuyLedgerTests/Parity/EpochMillisecondsTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityDatedInputProtocol.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityReminderLink.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryResult.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenarioRunner.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/DatasetChecksumParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/RepositoryScenariosParity.swift
  - apps/ios/BuyLedgerTests/SharedBridge/KotlinReference.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedInteropProbe.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SwiftExportCoroutineTests.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SwiftExportLifetimeTests.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SwiftExportPlatformTests.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SwiftExportValueTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotMigrationStatusTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotMoreTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationCountRow_英文最大字級_筆數完整換行.1.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.imported-dark.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.imported-light.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.importing-dark.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.importing-light.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.needsAttention-dark.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.needsAttention-light.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.notImported-dark.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.notImported-light.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMoreTests/settingsView_開啟AI摘要與生物辨識_顯示對應列.1.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMoreTests/settingsView_預設偏好_顯示版本與偏好列.1.png
  - apps/ios/BuyLedgerTests/Support/TemporaryLedgerDirectory.swift
  - apps/ios/BuyLedgerUITests/Screens/More/DataMigrationStatusScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/More/SettingsScreen.swift
  - apps/ios/BuyLedgerUITests/Support/LaunchOptions.swift
  - apps/ios/BuyLedgerUITests/Tests/More/DataMigrationStatusUITests.swift
  - apps/ios/CLAUDE.md
  - apps/ios/README.md
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/CoreModule.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/DataModule.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedConfiguration.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedKoin.kt
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/TestConfigurations.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/IosPlatformModule.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/MigrationModule.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEnvironment.kt
  - shared/build-logic/src/main/kotlin/buyledger.shared-module.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/LifecycleApiUsers.kt
  - shared/build.gradle.kts
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DatabaseHandle.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LedgerDatasetRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationState.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/RawLedgerRecordMapping.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/RawLedgerRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/LedgerDataset.kt
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/MigrationState.sq
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/ConstraintViolation.kt
  - shared/migration/build.gradle.kts
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/ImportComparison.kt
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/ImportOutcome.kt
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/ImportSource.kt
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/LedgerReset.kt
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/LegacyImportSession.kt
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/MigrationFinding.kt
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/MigrationLedger.kt
  - shared/migration/src/iosTest/kotlin/com/leoho/buyledger/shared/migration/MigrationTestLedger.kt
  - shared/migration/src/iosTest/kotlin/com/leoho/buyledger/shared/migration/TestImport.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/androidHostTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleVerifyTest.kt
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleTest.kt
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/SharedKoinTest.kt
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/LifecycleApiUsersTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/DatabaseHandleTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/LedgerDatasetRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/RawLedgerRecordMappingTest.kt
  - shared/data/src/iosTest/kotlin/com/leoho/buyledger/shared/data/ConstraintViolationTest.kt
  - shared/migration/src/iosTest/kotlin/com/leoho/buyledger/shared/migration/LedgerResetTest.kt
  - shared/migration/src/iosTest/kotlin/com/leoho/buyledger/shared/migration/LegacyImportSessionTest.kt
  - shared/migration/src/iosTest/kotlin/com/leoho/buyledger/shared/migration/MigrationLedgerTest.kt
-->

---
### Requirement: Order photos are stored once per content hash

Each order photo SHALL be stored as one file in the photo directory named by the lowercase hexadecimal SHA-256 of its bytes, and the database SHALL store only the order, the position, the hash and the byte count. Photos SHALL enter and leave the shared module as file paths: a caller SHALL hand over a new photo as the path of a staging file in the photo directory, which the photo store SHALL hash as a stream and atomically move to the hash name, and photo reads SHALL return file paths with their hashes and byte counts. A path that does not lie directly in the staging directory SHALL be refused with a failure before any file or row changes. Placing files, the transaction that references them, deleting files that lost their last reference, and cleanup SHALL run in one critical section per database, so that they never interleave. A photo file SHALL be deleted only after the transaction that removed its last reference has committed and a fresh check inside the critical section finds no reference. The contents and the directory entry of a placed photo SHALL be flushed to the storage device before the transaction that references it commits, and every database connection SHALL be configured so that a commit returns only after its contents are flushed to the storage device, so that a power loss never restores a reference to a deleted file. A failure while checking references or deleting files after the commit SHALL NOT change the result of the write, and SHALL leave the file for cleanup. Cleanup SHALL run only when the caller requests it, SHALL NOT run as part of opening a database, so that the photos of an interrupted import remain available to the next one, and SHALL delete only unreferenced hash files older than seven days and staging files older than one day. When a file with the same hash name already exists, the photo store SHALL keep it if its size matches and SHALL replace it atomically with the staging file otherwise; when the caller requires verification, it SHALL also recompute the hash of the existing file and replace it on a difference. The photo store SHALL offer a restore operation that places a staging file under an expected hash only when the hash of the staging file equals the expected hash.

#### Scenario: Two orders share a photo

- **GIVEN** two orders that contain the same photo bytes
- **WHEN** both orders are saved
- **THEN** the photo directory contains one file for those bytes, and removing one order leaves the file in place while removing both deletes it

#### Scenario: Interruption between the file and the rows

- **GIVEN** a photo file was moved into place eight days ago but the transaction that references it failed
- **WHEN** the database is opened again and cleanup is requested
- **THEN** opening deletes nothing, and cleanup deletes the unreferenced file and any staging file older than one day, and no photo row refers to a missing file

#### Scenario: A commit waits for the storage device

- **GIVEN** a database opened with the iOS driver
- **WHEN** the settings of the connection used by transactions and of the connection used by other reads are inspected
- **THEN** both use write-ahead logging, full synchronization and full flushing to the storage device

#### Scenario: A stored photo is handed over as a staging file

- **GIVEN** an order with a stored photo
- **WHEN** the path of that stored photo is handed over as the staging file of another order
- **THEN** the write fails, no row changes, and the photo of the first order can still be read

#### Scenario: Checking references fails after the commit

- **GIVEN** an order whose photo is replaced and a reference check that fails after the commit
- **WHEN** the write returns
- **THEN** it reports success, the order refers to the new photo, and the replaced file is still in the directory

#### Scenario: Cleanup does not race a write

- **GIVEN** a write has moved its photo into place and has not yet committed its rows
- **WHEN** cleanup is requested at the same moment
- **THEN** cleanup waits for the write, and after both finish the photo file exists and is referenced

#### Scenario: Another transaction reuses a photo that lost its last reference

- **GIVEN** transaction T1 removes the last reference to hash `H` and transaction T2 saves an order with a staging file whose hash is `H`, or, when T2 runs first, an order that reuses hash `H`
- **WHEN** both transactions finish in either order
- **THEN** the file for `H` exists and is referenced by the order saved in T2

#### Scenario: Restoring a missing photo file

- **GIVEN** a photo row with hash `H` whose file is missing
- **WHEN** a staging file whose hash is `H` is restored, and then a staging file with another hash is restored for `H`
- **THEN** the first restore places the file and the photos of the order can be read again, and the second restore fails and leaves the file unchanged

#### Scenario: A damaged file is replaced during a verified adoption

- **GIVEN** a file named `H` whose bytes changed while its size stayed the same
- **WHEN** a staging file whose hash is `H` is adopted with verification required
- **THEN** the damaged file is replaced and the verification mode of the dataset checksum reports no corruption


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
### Requirement: Reading a photo whose file is missing fails without partial results

When a photo row exists but its file is missing or its size differs from the recorded byte count, reading the photos of that order SHALL return a data corruption failure that names the order identifier and the hash, and SHALL NOT return the remaining photos. A write that reuses a photo by hash whose file is missing SHALL fail with the same failure and SHALL NOT write any row.

#### Scenario: One of two photo files was deleted

- **GIVEN** an order with two photos whose second file was deleted outside the app
- **WHEN** the photos of the order are read
- **THEN** the read returns a data corruption failure naming the order and the missing hash, and no photo list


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
### Requirement: Migration state is kept in key-value tables that survive clearing the ledger

The shared database SHALL keep migration state in a key-value table whose values are strings, and migration issues in a separate table whose entries carry a code, the entity, an identifier or position, and field names only, without names, notes or amounts. New keys SHALL NOT require a schema migration. Clearing the ledger SHALL delete every row of the ledger tables and the import completion marker in one transaction and SHALL keep all other migration state and the migration issues, so that a completion marker is present only when the ledger has been filled. The data module SHALL expose clearing only to the migration module and SHALL NOT offer an operation that deletes the database file.

#### Scenario: Clearing after a failed import

- **GIVEN** the migration state records two consecutive import failures and one migration issue
- **WHEN** the ledger is cleared
- **THEN** no ledger table has rows, the failure count is still two, and the issue is still recorded

#### Scenario: Clearing a filled ledger

- **GIVEN** a ledger with orders and an import completion marker
- **WHEN** the ledger is cleared
- **THEN** the order table is empty and the import completion marker is absent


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
### Requirement: One handle owns the database connection and can be closed and reopened

The data module SHALL own the database connection in one handle, and every repository SHALL obtain the connection from that handle for each operation and SHALL NOT keep it. Opening SHALL be split into two operations: opening an existing database, which SHALL decide by the existence of the file and by the schema version stored in it before the ledger database is opened, SHALL report a missing file as missing without creating any file, SHALL report a file in which no schema was ever created as missing without creating a table, and SHALL report a file that cannot be read or that has a newer schema version as a value; and creating a new database, which SHALL refuse when a file that has a schema or cannot be read exists, SHALL complete a file in which no schema was created, and SHALL be available only to the migration module. Both operations SHALL report success only after a query on the database has succeeded. Closing the handle SHALL wait for running operations; while it is closed, repository operations SHALL return an unavailable failure as a value. After the handle is opened again, existing repository instances SHALL use the new connection. No failure while opening or checking a damaged file SHALL terminate the process.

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
### Requirement: Repository writes match the Swift services

The shared repositories SHALL provide one operation for each operation of the Swift `OrderService`, `CampaignService` and `LookupService`, with the same name, the same failure cases, the same returned content and the same resulting data, with photo parameters and photo results expressed as file paths. Orders SHALL be read by date in descending order and campaigns by open date in descending order, and records with equal dates SHALL be ordered by identifier in ascending byte order. The catalog SHALL be ordered by the injected name collator, and callers SHALL NOT need to sort any read again. Names SHALL be matched, checked for conflicts and counted by Unicode canonical equivalence in every operation, including the operations in which the Swift services compare the stored bytes in a database query, and SHALL be stored and returned unchanged. When a name matches an existing category, payment method, order source, reconciliation status or fee item, the record SHALL keep its stored form, and the references that the operation rewrites SHALL use that stored form. A campaign, which is identified by its identifier, SHALL store its name in the submitted form. The fee and payment method names in the settings submitted by an order source edit SHALL be stored in the submitted form, except that merging into an existing order source SHALL keep the settings that the existing order source already stores. A payment method added to the accepted payment methods of an order source SHALL use the stored form of that payment method. The recorded scenarios SHALL NOT contain two names that differ only in their Unicode form, because the Swift services treat them as equal in some operations and as different in others. Each write operation SHALL run in one database transaction and SHALL return failures as values. The shared repositories SHALL differ from the Swift services in two cases that the app does not reach: a batch that contains the same new order identifier more than once SHALL store one order with the content and the photos of the last entry, and an operation that rewrites an order whose stored values cannot be parsed SHALL fail as a whole and name that order. Renaming or removing reference data SHALL update the affected orders through the shared order transformations. The currency metadata repository SHALL provide only data primitives, namely reading the last update time, replacing all records and reading all records, and SHALL NOT decide staleness or access the network. The fixture subject `repository-scenarios` SHALL record, from the Swift services running on an in-memory SwiftData store, sequences of operations with their results, including the returned content, and the final dataset snapshot, and the Kotlin repositories SHALL reproduce every recorded result and snapshot on every target.

#### Scenario: Creating an order with an existing identifier

- **GIVEN** an order with identifier `A0001` exists
- **WHEN** another order with identifier `A0001` is created
- **THEN** the repository returns the identifier collision failure for `A0001` and the stored orders are unchanged, as in the recorded Swift scenario

#### Scenario: Saving an order whose identifier does not exist

- **GIVEN** no order with identifier `A0009` exists
- **WHEN** an order `A0009` with one photo is saved through the single-order save operation
- **THEN** the order and its photo are inserted, as in the recorded Swift scenario

#### Scenario: Renaming a fee item used by orders

- **GIVEN** orders that contain fee entries named `Fee A` and `Fee B` with the same calculation, rate base and rounding
- **WHEN** the fee item `Fee B` is renamed to `Fee A`
- **THEN** the final dataset snapshot equals the snapshot recorded from the Swift services for the same scenario

#### Scenario: A name stored in two Unicode forms

- **GIVEN** a payment method whose name is stored in NFC and an order that stores the same name in NFD
- **WHEN** the orders of the payment method are counted and the payment method is renamed
- **THEN** the count includes the order and the order carries the new name

#### Scenario: Merging into a name stored in another Unicode form

- **GIVEN** a payment method stored in NFD and an order that refers to a payment method `old`
- **WHEN** `old` is renamed to the NFC form of the stored name
- **THEN** one payment method remains with its NFD form, and the order refers to the NFD form

#### Scenario: Renaming a campaign to another Unicode form

- **GIVEN** a campaign stored in NFC and an order that carries its name in NFC
- **WHEN** the campaign is renamed to the NFD form of the same name
- **THEN** the campaign is stored in NFD, and the order keeps the NFC form

#### Scenario: Renaming a category used by a damaged order

- **GIVEN** an order `A0001` that uses the category `Snacks` and whose stored charged amount cannot be parsed
- **WHEN** `Snacks` is renamed
- **THEN** the operation fails and names `A0001`, and the category and all orders are unchanged

#### Scenario: A batch repeats a new identifier

- **GIVEN** no order with identifier `A0001` exists
- **WHEN** two orders with identifier `A0001` are saved in one batch
- **THEN** one order `A0001` exists with the content and the photos of the second entry

#### Scenario: A read returns a different order

- **GIVEN** the Kotlin order fetch returns orders in a different order than the Swift service
- **WHEN** the Kotlin repository scenario tests run
- **THEN** the scenario that fetches orders fails on the returned content

#### Scenario: Orders with the same date

- **GIVEN** orders `A0003`, `A0001` and `A0002` saved in that sequence with the same date
- **WHEN** the orders are fetched
- **THEN** they are returned as `A0001`, `A0002`, `A0003`, as in the recorded Swift scenario

#### Scenario: A Kotlin write rule diverges

- **GIVEN** the Kotlin campaign removal no longer removes the campaign name from orders
- **WHEN** the Kotlin repository scenario tests run
- **THEN** the scenario for campaign removal fails and names the first differing record


<!-- @trace
source: 06-legacy-store-import
updated: 2026-12-24
code:
  - .github/workflows/ci.yml
  - README.md
  - apps/ios/BuyLedger/App/AppLaunchConfigurator.swift
  - apps/ios/BuyLedger/App/BuyLedgerApp.swift
  - apps/ios/BuyLedger/App/Migration/MigrationAssembly.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestHarness.swift
  - apps/ios/BuyLedger/App/Testing/Configuration/BLUITestConfiguration.swift
  - apps/ios/BuyLedger/App/Testing/Configuration/BLUITestMigration.swift
  - apps/ios/BuyLedger/App/Testing/Overrides/DependencyValues+BLUITestOverrides.swift
  - apps/ios/BuyLedger/Core/Extensions/String+Extensions.swift
  - apps/ios/BuyLedger/Core/Extensions/URL+Extensions.swift
  - apps/ios/BuyLedger/Core/Migration/Backup/MigrationBackupError.swift
  - apps/ios/BuyLedger/Core/Migration/Backup/MigrationBackupPurpose.swift
  - apps/ios/BuyLedger/Core/Migration/Backup/MigrationColdBackup.swift
  - apps/ios/BuyLedger/Core/Migration/Backup/SQLiteConnection.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/CanonicalDecimal.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/CanonicalDecimalError.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/Data+SHA256.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/DatasetEntity.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/DatasetLine.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/DatasetValue.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/EpochMilliseconds.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/LedgerDatasetChecksum.swift
  - apps/ios/BuyLedger/Core/Migration/Checksum/LedgerDatasetReport.swift
  - apps/ios/BuyLedger/Core/Migration/Engine/MigrationAttentionReason.swift
  - apps/ios/BuyLedger/Core/Migration/Engine/MigrationEngine.swift
  - apps/ios/BuyLedger/Core/Migration/Engine/MigrationMode.swift
  - apps/ios/BuyLedger/Core/Migration/Engine/MigrationOperations.swift
  - apps/ios/BuyLedger/Core/Migration/Engine/MigrationRequest.swift
  - apps/ios/BuyLedger/Core/Migration/FormatStyle+MigrationTimestamp.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyImportOutcome.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyImportResult.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyLedgerExporter.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyLedgerFinding.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyLedgerScanner.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyNameScanner.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyRecordConverter.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyRecordScanner.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyStoreFile.swift
  - apps/ios/BuyLedger/Core/Migration/Import/LegacyStoreImporter.swift
  - apps/ios/BuyLedger/Core/Migration/Import/MigrationImportSummary.swift
  - apps/ios/BuyLedger/Core/Migration/Ledger/MigrationIssue.swift
  - apps/ios/BuyLedger/Core/Migration/Ledger/SharedLedger.swift
  - apps/ios/BuyLedger/Core/Migration/Ledger/SharedLedgerAccess.swift
  - apps/ios/BuyLedger/Core/Migration/Ledger/SharedLedgerStatus.swift
  - apps/ios/BuyLedger/Core/Migration/MigrationFileLocations.swift
  - apps/ios/BuyLedger/Core/Migration/Service/MigrationReport.swift
  - apps/ios/BuyLedger/Core/Migration/Service/MigrationReporter.swift
  - apps/ios/BuyLedger/Core/Migration/Service/MigrationService.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyCampaign.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyFeeItem.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyLedgerSnapshot.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyOrder.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyOrderSource.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyPaymentMethod.swift
  - apps/ios/BuyLedger/Core/Migration/Snapshot/LegacyReminderLink.swift
  - apps/ios/BuyLedger/Core/Migration/State/MigrationPrimaryStore.swift
  - apps/ios/BuyLedger/Core/Migration/State/MigrationSequences.swift
  - apps/ios/BuyLedger/Core/Migration/State/MigrationState.swift
  - apps/ios/BuyLedger/Core/Migration/State/MigrationStateError.swift
  - apps/ios/BuyLedger/Core/Migration/State/MigrationStateStore.swift
  - apps/ios/BuyLedger/Core/Migration/State/SharedDatabaseMarkers.swift
  - apps/ios/BuyLedger/Core/SharedBridge/KotlinReference.swift
  - apps/ios/BuyLedger/Core/SharedBridge/SharedNamespaces.swift
  - apps/ios/BuyLedger/Core/Telemetry/TelemetryService.swift
  - apps/ios/BuyLedger/Features/App/Presentation/Root/RootFeature.swift
  - apps/ios/BuyLedger/Features/App/Presentation/Root/RootView.swift
  - apps/ios/BuyLedger/Features/App/Presentation/RootLaunch/RootLaunchFeature.swift
  - apps/ios/BuyLedger/Features/App/Presentation/RootLaunch/RootLaunchOperations.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/MigrationCountRow.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/MigrationIssueKind.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/MigrationIssueRow.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/MigrationModeStyle.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/MigrationStatusFeature.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/MigrationStatus/MigrationStatusView.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/Root/SettingsFeature.swift
  - apps/ios/BuyLedger/Features/Settings/Presentation/Root/SettingsView.swift
  - apps/ios/BuyLedger/Resources/Localizable.xcstrings
  - apps/ios/BuyLedger/Resources/PrivacyInfo.xcprivacy
  - apps/ios/BuyLedgerAccessibilityIDs/BLAccessibilityID+More.swift
  - apps/ios/BuyLedgerTests/App/Migration/MigrationAssemblyTests.swift
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestConfigurationTests.swift
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestHarnessMigrationTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Backup/MigrationColdBackupTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Checksum/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Checksum/EpochMillisecondsTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationEngineModeStreamTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationEngineProbe.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationEngineTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationImportFlowTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationModeTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationMoveAsideTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationOperations+TestSupport.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Engine/MigrationPreconditionTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Import/LegacyDatabaseSpy.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Import/LegacyImportOutcomeTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Import/LegacyLedgerExporterTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Import/LegacyLedgerScannerTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Import/LegacyStoreFileTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Import/MigrationImportSummaryTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Ledger/SharedLedgerAccessTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/MigrationFileLocationsTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/MigrationTestDevice.swift
  - apps/ios/BuyLedgerTests/Core/Migration/Snapshot/LegacyLedgerSnapshotTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/State/MigrationStateStoreEstablishTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/State/MigrationStateStoreReadTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/State/MigrationStateStoreSequenceTests.swift
  - apps/ios/BuyLedgerTests/Core/Migration/State/MigrationStateStoreTestSupport.swift
  - apps/ios/BuyLedgerTests/Core/Migration/State/MigrationStateStoreUpdateTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureCampaignLoadingTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureCurrencyCodesTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureForegroundTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLoadRequestsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootLaunchFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Settings/MigrationStatus/MigrationIssueKindTests.swift
  - apps/ios/BuyLedgerTests/Features/Settings/MigrationStatus/MigrationStatusFeatureTests.swift
  - apps/ios/BuyLedgerTests/Fixtures/LegacyLedgerSnapshot+Fixture.swift
  - apps/ios/BuyLedgerTests/Guards/DatasetSerializationKeysTests.swift
  - apps/ios/BuyLedgerTests/Guards/PrivacyManifestTests.swift
  - apps/ios/BuyLedgerTests/Guards/UncheckedSendableScanTests.swift
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimal+Parity.swift
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimal.swift
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalError.swift
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/Data+SHA256.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetEntity+Parity.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetEntity.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetLine.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/DatasetValue.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetChecksum.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LedgerDatasetReport.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LegacyLedgerSnapshot+PhotoHashes.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/LegacyOrder+PhotoHashes.swift
  - apps/ios/BuyLedgerTests/Parity/Dataset/ParityDatasetReport.swift
  - apps/ios/BuyLedgerTests/Parity/EpochMilliseconds+Parity.swift
  - apps/ios/BuyLedgerTests/Parity/EpochMilliseconds.swift
  - apps/ios/BuyLedgerTests/Parity/EpochMillisecondsTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityDatedInputProtocol.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityReminderLink.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryResult.swift
  - apps/ios/BuyLedgerTests/Parity/RepositoryScenarios/RepositoryScenarioRunner.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/DatasetChecksumParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/RepositoryScenariosParity.swift
  - apps/ios/BuyLedgerTests/SharedBridge/KotlinReference.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedInteropProbe.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SwiftExportCoroutineTests.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SwiftExportLifetimeTests.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SwiftExportPlatformTests.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SwiftExportValueTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotMigrationStatusTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotMoreTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationCountRow_英文最大字級_筆數完整換行.1.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.imported-dark.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.imported-light.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.importing-dark.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.importing-light.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.needsAttention-dark.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.needsAttention-light.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.notImported-dark.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMigrationStatusTests/migrationStatusView_四種狀態_顯示對應內容-example-style.notImported-light.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMoreTests/settingsView_開啟AI摘要與生物辨識_顯示對應列.1.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMoreTests/settingsView_預設偏好_顯示版本與偏好列.1.png
  - apps/ios/BuyLedgerTests/Support/TemporaryLedgerDirectory.swift
  - apps/ios/BuyLedgerUITests/Screens/More/DataMigrationStatusScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/More/SettingsScreen.swift
  - apps/ios/BuyLedgerUITests/Support/LaunchOptions.swift
  - apps/ios/BuyLedgerUITests/Tests/More/DataMigrationStatusUITests.swift
  - apps/ios/CLAUDE.md
  - apps/ios/README.md
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/CoreModule.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/DataModule.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedConfiguration.kt
  - shared/bridge/src/commonMain/kotlin/com/leoho/buyledger/shared/bridge/SharedKoin.kt
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/TestConfigurations.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/IosPlatformModule.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/MigrationModule.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEnvironment.kt
  - shared/build-logic/src/main/kotlin/buyledger.shared-module.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/CheckModuleLayers.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/LifecycleApiUsers.kt
  - shared/build.gradle.kts
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/DatabaseHandle.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/LedgerDatasetRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationState.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepository.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/RawLedgerRecordMapping.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/RawLedgerRecords.kt
  - shared/data/src/commonMain/kotlin/com/leoho/buyledger/shared/data/checksum/LedgerDataset.kt
  - shared/data/src/commonMain/sqldelight/com/leoho/buyledger/shared/data/schema/MigrationState.sq
  - shared/data/src/iosMain/kotlin/com/leoho/buyledger/shared/data/ConstraintViolation.kt
  - shared/migration/build.gradle.kts
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/ImportComparison.kt
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/ImportOutcome.kt
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/ImportSource.kt
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/LedgerReset.kt
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/LegacyImportSession.kt
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/MigrationFinding.kt
  - shared/migration/src/iosMain/kotlin/com/leoho/buyledger/shared/migration/MigrationLedger.kt
  - shared/migration/src/iosTest/kotlin/com/leoho/buyledger/shared/migration/MigrationTestLedger.kt
  - shared/migration/src/iosTest/kotlin/com/leoho/buyledger/shared/migration/TestImport.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/androidHostTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleVerifyTest.kt
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/CoreModuleTest.kt
  - shared/bridge/src/commonTest/kotlin/com/leoho/buyledger/shared/bridge/SharedKoinTest.kt
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/LifecycleApiUsersTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/DatabaseHandleTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/LedgerDatasetRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/MigrationStateRepositoryTest.kt
  - shared/data/src/commonTest/kotlin/com/leoho/buyledger/shared/data/RawLedgerRecordMappingTest.kt
  - shared/data/src/iosTest/kotlin/com/leoho/buyledger/shared/data/ConstraintViolationTest.kt
  - shared/migration/src/iosTest/kotlin/com/leoho/buyledger/shared/migration/LedgerResetTest.kt
  - shared/migration/src/iosTest/kotlin/com/leoho/buyledger/shared/migration/LegacyImportSessionTest.kt
  - shared/migration/src/iosTest/kotlin/com/leoho/buyledger/shared/migration/MigrationLedgerTest.kt
-->

---
### Requirement: The shared database schema evolves only through verified migrations

The shared database schema SHALL be defined by schema files that describe its current version, and every version after the first SHALL be reached by a numbered migration file. A schema snapshot SHALL be committed for every version. The build SHALL migrate every snapshot to the current version and SHALL fail when the result differs from the schema files or when the snapshot of a version is absent. The snapshot of a version that has been distributed in a build SHALL NOT be changed. Schema and query files SHALL use only syntax supported by SQLite 3.32, and the build SHALL be configured with a dialect that rejects newer syntax. The database location SHALL be supplied by the caller, and the data module SHALL NOT choose platform paths itself.

#### Scenario: A broken migration

- **WHEN** a migration file refers to a column that does not exist
- **THEN** the shared build fails before any test runs

#### Scenario: A schema change without a migration

- **GIVEN** a committed snapshot of the current version
- **WHEN** a column is added to a schema file and no migration file is added
- **THEN** the shared build fails and reports that the migrated snapshot differs from the schema files

#### Scenario: A version without a snapshot

- **WHEN** a migration file to version 2 exists and no snapshot of version 2 is committed
- **THEN** the shared build fails and names version 2

#### Scenario: A query uses newer syntax

- **WHEN** a query file uses a `RETURNING` clause
- **THEN** the shared build fails before any test runs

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