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

The shared repositories SHALL provide one operation for each operation of the Swift `OrderService`, `CampaignService` and `LookupService`, with the same name, the same failure cases, the same returned content and the same resulting data, with photo parameters and photo results expressed as file paths. Orders SHALL be read by date in descending order and campaigns by open date in descending order, and records with equal dates SHALL be ordered by identifier in ascending byte order. The catalog SHALL be ordered by the injected name collator, and callers SHALL NOT need to sort any read again. Names SHALL be matched, checked for conflicts and counted by Unicode canonical equivalence in every operation, including the operations in which the Swift services compare the stored bytes in a database query, and SHALL be stored and returned unchanged. When a name matches an existing category, payment method, order source, reconciliation status or fee item, the record SHALL keep its stored form, and the references that the operation rewrites SHALL use that stored form. A campaign, which is identified by its identifier, SHALL store its name in the submitted form. The fee and payment method names in the settings submitted by an order source edit SHALL be stored in the submitted form, except that merging into an existing order source SHALL keep the settings that the existing order source already stores. A payment method added to the accepted payment methods of an order source SHALL use the stored form of that payment method. The recorded scenarios SHALL NOT contain two names that differ only in their Unicode form, because the Swift services treat them as equal in some operations and as different in others, and SHALL NOT contain a write that is based on outdated content or that changes an order, a campaign or a lookup item that does not exist, because the SwiftData implementation repeats writes that the shared database has already accepted and does not check what the caller saw. Each write operation SHALL run in one database transaction and SHALL return failures as values. The shared repositories SHALL differ from the SwiftData implementation in three cases: an order write that is based on outdated content SHALL be rejected as defined by "A whole-order save is checked against the content it was based on" and "A status update changes one field inside its transaction", a write of a campaign or a lookup item that is based on outdated content SHALL be rejected as defined by "Campaigns and lookup items are written on top of the content the caller saw", and an operation that rewrites an order whose stored values cannot be parsed SHALL fail as a whole and name that order. Renaming or removing reference data SHALL update the affected orders through the shared order transformations. The currency metadata repository SHALL provide only data primitives, namely reading the last update time, replacing all records and reading all records, and SHALL NOT decide staleness or access the network. The fixture subject `repository-scenarios` SHALL record, from the Swift services running on an in-memory SwiftData store, sequences of operations with their results, including the returned content, and the final dataset snapshot, and the Kotlin repositories SHALL reproduce every recorded result and snapshot on every target.

#### Scenario: Creating an order with an existing identifier

- **GIVEN** an order with identifier `A0001` exists
- **WHEN** another order with identifier `A0001` is created
- **THEN** the repository returns the identifier collision failure for `A0001` and the stored orders are unchanged, as in the recorded Swift scenario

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

#### Scenario: Saving an order with its photos

- **GIVEN** an order `A0009` with one photo
- **WHEN** it is saved with another photo and its stored content as the base
- **THEN** the order has only the new photo, as in the recorded Swift scenario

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

---
### Requirement: A whole-order save is checked against the content it was based on

Every operation that stores the whole content of an existing order SHALL take the content that the caller read before editing as its base, and SHALL compare that base with the stored order inside the transaction that performs the write. It SHALL write only when both are equal. The comparison SHALL cover every stored field except the photos, and SHALL ignore the letter case of item identifiers. Two dates SHALL be equal only when they are the same instant. An operation that also replaces the photos of the order SHALL take the hashes of the photos that the caller read, in their stored order, and SHALL write only when they equal the hashes stored for the order. An operation that leaves the photos unchanged SHALL NOT compare them.

When the base or the photo hashes differ, or when the order no longer exists, the operation SHALL change no row and no stored photo and SHALL return a conflict that carries the current order, and its current photo references when the operation replaces the photos, or no order when it was deleted. The staged photo files SHALL stay in place for the caller to remove. A merge SHALL first check the identifier of the new order and SHALL then compare every source order with the content that the merge was calculated from; when any source differs or no longer exists, it SHALL write nothing and SHALL return the current content of the sources that still exist. No operation SHALL insert an order through a save, and no operation SHALL store the whole content of an existing order without a base.

#### Scenario: Saving with an outdated base

- **GIVEN** an order `A0001` that was read with the category `Snacks`, after which the category was renamed to `Food`
- **WHEN** `A0001` is saved with new notes and the content read earlier as its base
- **THEN** the save returns a conflict that carries `A0001` with the category `Food`, and the stored order keeps its notes

#### Scenario: Saving an order that was deleted

- **GIVEN** an order `A0001` that was read and then removed
- **WHEN** `A0001` is saved with the content read earlier as its base
- **THEN** the save returns a conflict without a current order, and no order `A0001` exists

#### Scenario: A merge source changed

- **GIVEN** a merge calculated from the orders `A0001` and `A0002`, after which the charged amount of `A0002` changed
- **WHEN** the merge is saved
- **THEN** the merge returns the current `A0001` and `A0002`, no merged order exists, and both sources keep their status

#### Scenario: A rejected save with a new photo

- **GIVEN** an order with one stored photo, an outdated base and a staged photo file
- **WHEN** the order is saved with the staged photo
- **THEN** the save returns a conflict, the stored photo is unchanged, and the staged file still exists

#### Scenario: Only the photos changed elsewhere

- **GIVEN** an order whose photo `P1` was read and then replaced by `P2`, while every other field is unchanged
- **WHEN** the order is saved with a new photo and the hash of `P1` as the photos that the caller read
- **THEN** the save returns a conflict that carries the reference of `P2`, and `P2` is still stored

#### Scenario: Saving without touching the photos

- **GIVEN** the same order after `P1` was replaced by `P2`
- **WHEN** the notes of the order are saved without replacing the photos
- **THEN** the save succeeds, and `P2` is still stored

---
### Requirement: A status update changes one field inside its transaction

Updating the status or the receipt status of orders SHALL read each order inside the transaction, SHALL change only that field, SHALL skip identifiers that no longer exist, and SHALL return the orders as stored. The caller SHALL pass the status that it saw for every order. When an order is stored as merged and the caller saw another status, the operation SHALL write nothing for the whole batch and SHALL return a conflict that carries the current orders. When the caller saw merged, the status MAY be changed. Setting the status merged SHALL be refused, because only a merge produces it.

#### Scenario: Status and receipt status change at the same time

- **WHEN** the status and the receipt status of the same order are changed before either write has returned
- **THEN** the stored order carries both changes

#### Scenario: An update after another field changed

- **GIVEN** an order whose notes changed after the caller read it
- **WHEN** the caller sets its status to purchased
- **THEN** the stored order has the status purchased and the changed notes

#### Scenario: One order of a batch has been merged

- **GIVEN** the orders `A0001` and `A0002`, which the caller saw as confirmed, after which `A0002` was merged into another order
- **WHEN** the caller sets both to purchased
- **THEN** the update returns a conflict that carries `A0002` as merged, and both orders keep their stored status

#### Scenario: Changing an order that is shown as merged

- **GIVEN** an order that is stored as merged and that the caller saw as merged
- **WHEN** the caller sets its status to purchased
- **THEN** the order is stored as purchased

#### Scenario: Setting the status merged

- **WHEN** a status update asks for the status merged
- **THEN** it is refused and no order changes

---
### Requirement: Every change of the ledger content advances one change sequence

The shared database SHALL provide one change sequence that only increases and that says nothing about what changed. It SHALL advance after a ledger write has changed the database and has been handed to the write-back, after the ledger was imported or cleared, and after the database was opened, created, closed or moved aside. A write that changed nothing, that is, one that inserted, rewrote and deleted no row, SHALL NOT advance it, and neither SHALL statistics, migration records or cached currency metadata; rewriting a row with the same content counts as a change. Every reader of the ledger SHALL use this one sequence to decide whether its content is current.

#### Scenario: A write that changes the ledger

- **GIVEN** a reader that observes the change sequence
- **WHEN** a campaign is renamed
- **THEN** the sequence increases by 1, and the write-back of the rename has been queued when the reader is told

#### Scenario: A write that is rejected

- **WHEN** an order is saved with an outdated base, or a new order uses an existing identifier
- **THEN** the change sequence stays the same

#### Scenario: A write that changes nothing

- **WHEN** a fee item that does not exist is removed, or a category that already exists is added
- **THEN** the write succeeds, the change sequence stays the same, and nothing is written back

#### Scenario: Recording statistics

- **WHEN** the number of write-backs is recorded in the migration state
- **THEN** the change sequence stays the same

#### Scenario: Importing the ledger

- **WHEN** an import commits
- **THEN** the change sequence increases, and a reader that reads afterwards receives the imported orders

---
### Requirement: Readers of a query share one source that reads again after changes

For every ledger query that a shared store observes, the shared module SHALL provide one source. All subscribers of a source SHALL receive the result of the same read, and a subscriber that joins while others are subscribed SHALL receive the latest result immediately, except that a fetch failure from before it joined SHALL NOT be delivered to it: the source SHALL read again instead, and the subscriber SHALL receive that result. A subscriber that is still handling a result when further reads finish SHALL then receive only the newest of their results, whether it is content or a failure, so that outdated results do not pile up. The source SHALL read again after the change sequence advanced and when a retry is requested; changes that arrive during a read SHALL lead to one further read. Each result SHALL carry the change sequence from before its read. A read that fails, also with an unexpected exception, SHALL deliver a fetch failure and SHALL NOT end the source. When the app returns to the foreground and its data can be used, every source whose latest read failed, completely or for some of the lookup kinds, SHALL read once more; the other sources SHALL NOT read. When the last subscriber leaves, the source SHALL stop reading and SHALL drop its result, so that the next subscriber never receives outdated content.

#### Scenario: Two subscribers

- **GIVEN** two subscribers of the order query
- **WHEN** an order is created
- **THEN** the orders are read once and both subscribers receive the new order

#### Scenario: Several changes during one read

- **GIVEN** a read of the orders in progress
- **WHEN** three orders are created before it returns
- **THEN** one further read runs, and its result contains the three orders

#### Scenario: A read fails unexpectedly

- **GIVEN** a source whose read raises an unexpected exception once
- **WHEN** a subscriber receives the failure and requests a retry
- **THEN** the source reads again and delivers the orders

#### Scenario: Joining after a failed read

- **GIVEN** a source with one subscriber whose latest read failed
- **WHEN** another subscriber joins
- **THEN** the orders are read once more, and the first result of the new subscriber is the result of that read

#### Scenario: Subscribing again later

- **GIVEN** a source whose only subscriber left, after which an order was created
- **WHEN** a new subscriber arrives
- **THEN** its first result contains the new order

#### Scenario: A subscriber that cannot keep up

- **GIVEN** a subscriber that is still handling its first result
- **WHEN** a read delivers the order A1, the following read fails, and the subscriber then continues
- **THEN** it receives only the failure, and a requested retry delivers the current orders

#### Scenario: Returning to the foreground after a failed read

- **GIVEN** a screen that keeps showing its previous orders because the read after a change failed
- **WHEN** the app returns to the foreground
- **THEN** the orders are read once more and the screen shows the changed order, and returning to the foreground again reads nothing

---
### Requirement: Campaigns and lookup items are written on top of the content the caller saw

Saving or renaming a campaign, and updating a fee item, an order source or a payment method, SHALL take the content that the caller read before the change as its base, and SHALL compare that base with the stored content in the same transaction as the write. It SHALL write only when both are equal. Two dates SHALL be equal only when they are the same instant. When the stored content differs, or when the record no longer exists, the operation SHALL change no row, SHALL NOT create a record, and SHALL return a conflict that carries the current record, or no record when it was deleted. A new campaign SHALL be written without a base, and SHALL be refused with a conflict when its identifier is already used. Renaming a category or a reconciliation status SHALL return a conflict in the same way when the original name no longer exists.

Renaming or removing a campaign SHALL rewrite the orders that hold the name stored in the database, and SHALL NOT use a name supplied by the caller. Removing a campaign that no longer exists SHALL succeed without changing any row. A conflict that meets the automatic closing of a campaign SHALL be skipped without a message, and the campaign SHALL be evaluated again only at the next time that `campaign-management` defines.

#### Scenario: Saving a campaign that was closed automatically

- **GIVEN** a campaign that was read as ongoing and was closed automatically afterwards
- **WHEN** the campaign is saved with new notes and the content read earlier as its base
- **THEN** the save returns a conflict that carries the closed campaign, and the stored campaign keeps its closed status and its notes

#### Scenario: Removing a campaign that was renamed

- **GIVEN** the campaign `Spring` was renamed to `Summer`, and its orders hold the name `Summer`
- **WHEN** a screen that still shows `Spring` removes the campaign
- **THEN** the campaign no longer exists, and no order holds the name `Summer`

#### Scenario: Updating a fee item that was removed

- **GIVEN** a fee item `Shipping` that was read and then removed
- **WHEN** `Shipping` is updated with the content read earlier as its base
- **THEN** the update returns a conflict without a current record, and no fee item is created

#### Scenario: Renaming a category that was renamed elsewhere

- **GIVEN** the category `Snacks` was renamed to `Food` after the caller read it
- **WHEN** the caller renames `Snacks` to `Sweets`
- **THEN** the rename returns a conflict, and the categories contain `Food` and not `Sweets`

#### Scenario: Automatic closing meets a newer change

- **WHEN** a campaign is edited after the campaign list read it and before its automatic closing is written
- **THEN** the closing writes nothing and shows no message, and the edited campaign stays ongoing until the closing is evaluated after the next launch or on the next day
