# persistence-error-contract Specification

## Purpose

Define typed error contracts for SwiftData persistence, repository boundaries, and store recovery.

## Requirements

### Requirement: Persistence storage failures use a shared typed error

The persistence layer SHALL expose PersistenceError as an Error and Sendable enum with fetchFailed, saveFailed, and containerCreationFailed cases. PersistenceError SHALL NOT conform to Equatable. Each case that wraps a failure SHALL carry that failure under an underlying label whose type is constrained to Error and Sendable, rather than only its localized description. A framework error SHALL be bridged to NSError when it is wrapped, so that its domain, code, and user info survive the boundary. An error type the application itself defines SHALL be carried without bridging, so that a caller can pattern-match its fields. SwiftData fetch failures inside a database read or write SHALL map to fetchFailed, save failures SHALL map to saveFailed, and ModelContainer creation failures SHALL map to containerCreationFailed. Callers that need to distinguish cases SHALL pattern-match the case rather than compare whole values.

#### Scenario: A fetch failure is classified as a fetch failure

- **WHEN** a service's database transaction cannot complete a SwiftData fetch
- **THEN** the service throws PersistenceError.fetchFailed carrying the bridged source error

##### Example: Fetching an unreadable store

- **GIVEN** the database read reports a fetch failure carrying an underlying error
- **WHEN** `OrderService.fetchOrders` performs the fetch inside a database read
- **THEN** it throws `PersistenceError.fetchFailed(underlying:)` whose underlying error has the same domain, code, and localized description as the reported error

#### Scenario: A save failure is classified as a save failure

- **WHEN** the database cannot complete the save at the end of a write transaction
- **THEN** the write throws the caller's error type wrapping PersistenceError.saveFailed carrying the bridged source error

##### Example: Saving a campaign that SwiftData rejects

- **GIVEN** SwiftData rejects the save because a relationship exceeds its maximum count
- **WHEN** `CampaignService.saveCampaign` saves a campaign
- **THEN** it throws `PersistenceError.saveFailed(underlying:)` whose underlying error has the same domain and code as the error SwiftData reported

#### Scenario: A container creation failure is classified as a container failure

- **WHEN** PersistenceContainer cannot create a ModelContainer
- **THEN** the container factory maps the source error to PersistenceError.containerCreationFailed carrying the bridged error

##### Example: Store parent path is a file

- **GIVEN** ModelContainer creation fails because the store's parent path is an existing file
- **WHEN** the persistence container factory creates a container
- **THEN** the operation maps it to `PersistenceError.containerCreationFailed(underlying:)` whose underlying error has the same domain and code as the reported error

#### Scenario: The original failure survives the boundary

- **WHEN** a caller inspects a thrown PersistenceError for diagnostics
- **THEN** the underlying value reports the domain, code, and user info of the failure the framework raised, not a message string reconstructed from it


<!-- @trace
source: service-database-layer-alignment
updated: 2026-09-30
code:
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/dashboardViewBaseline.1.png
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactView_長內容訂單清單_避免撐寬版面.1.png
  - apps/ios/BuyLedger/Core/Dependencies/OrderService+Reads.swift
  - apps/ios/BuyLedgerTests/AppConfigurationStoreTests.swift
  - apps/ios/BuyLedgerTests/PersistenceRecoveryTests.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupItemOperations.swift
  - apps/ios/BuyLedgerTests/SnapshotTests.swift
  - apps/ios/BuyLedger/Core/Persistence/OrderPersistenceError.swift
  - apps/ios/BuyLedger/Core/Persistence/PersistenceRecoveryError.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestPhotoCache.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditView_一般既有訂單_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/Mocks/MockURLProtocol.swift
  - apps/ios/BuyLedger/Core/Dependencies/OpenSettingsClient.swift
  - apps/ios/BuyLedger/App/BuyLedgerApp.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestSettingsStore.swift
  - apps/ios/BuyLedger/Features/Orders/Data/PhotoService+Dependency.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanScenario+BoundaryCases.swift
  - apps/ios/BuyLedger/Core/Storage/AppConfigurationStore.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanScenario+TestValueCases.swift
  - apps/ios/BuyLedger/Features/Settings/Data/SettingsService+Preview.swift
  - apps/ios/BuyLedger/Core/Dependencies/ReconciliationStatusService.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignDateSection.swift
  - apps/ios/BuyLedger/Resources/Config.example.xcconfig
  - apps/ios/BuyLedgerTests/HTTPClientTests.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CalendarReminderService+Dependency.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestFirstReadGate.swift
  - apps/ios/BuyLedger/Core/Dependencies/CampaignService+Preview.swift
  - apps/ios/BuyLedgerTests/PersistenceFailureFeatureTests.swift
  - apps/ios/BuyLedgerTests/UserDefaultsStoreTests.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestHarness.swift
  - apps/ios/BuyLedger/Core/Networking/HTTPClientProtocol.swift
  - apps/ios/BuyLedger/Features/AISummary/Data/AISummaryService+Preview.swift
  - apps/ios/BuyLedgerTests/Mocks/MockHTTPClient.swift
  - apps/ios/BuyLedger/Core/Persistence/BuyLedgerDatabaseProtocol.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/persistenceFailureViewBaseline.1.png
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/CampaignReminderRepository.swift
  - apps/ios/BuyLedgerTests/PaymentMethodServiceTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/CategoryService+Dependency.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupManagementFeature.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactView_一般訂單清單_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderDetailView_成本明細內容_符合基準圖.1.png
  - apps/ios/BuyLedger/Features/AISummary/Data/OllamaChatRequest.swift
  - apps/ios/BuyLedgerTests/BuyLedgerDatabaseTests.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanScenario+DependencyCases.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests+Scanner.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests+PaymentMethodCorrection.swift
  - apps/ios/BuyLedgerTests/NameLookupPersistenceTests.swift
  - apps/ios/BuyLedgerTests/OrdersLoadStateTests.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignFeature.swift
  - apps/ios/BuyLedger/Core/Persistence/PaymentMethodPersistenceError.swift
  - apps/ios/BuyLedgerTests/AISummaryFeatureTests.swift
  - apps/ios/BuyLedger/Features/AISummary/AISummaryFeature.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestCurrencyMetadataConfigurationStore.swift
  - apps/ios/BuyLedger/Core/Dependencies/ReconciliationStatusService+Preview.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests+Failures.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CalendarReminderError.swift
  - apps/ios/BuyLedgerTests/OrderPersistence+LookupTesting.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestStubs.swift
  - apps/ios/BuyLedger/Features/Orders/Data/PhotoImportResult.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteView_非零試算輸入_顯示成本與建議售價.1.png
  - apps/ios/BuyLedger/Core/Dependencies/PaymentMethodService+Dependency.swift
  - apps/ios/BuyLedgerTests/ReconciliationStatusServiceTests.swift
  - apps/ios/BuyLedger/Features/Orders/Data/PhotoService+Preview.swift
  - apps/ios/BuyLedgerTests/FxFeatureTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderService+Preview.swift
  - apps/ios/BuyLedger/Core/Persistence/PersistenceError.swift
  - apps/ios/BuyLedger/Core/Dependencies/BiometricAuthClient.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestLoadSource.swift
  - apps/ios/BuyLedgerTests/BuyLedgerDatabaseTests+Preview.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderSourceService.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/blBarChartThirtyDaysBaseline.1.png
  - apps/ios/BuyLedger/Core/Dependencies/CurrencyMetadataService+Preview.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersView_寬版多選模式_顯示選取列.1.png
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests+TestValueRules.swift
  - apps/ios/BuyLedgerTests/ResidueProbeModels.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderService.swift
  - apps/ios/BuyLedger/Core/Dependencies/PhotoClient.swift
  - apps/ios/BuyLedger/Core/Storage/PreviewAppConfigurationStore.swift
  - apps/ios/BuyLedger/Features/App/Data/PersistenceRecoveryService.swift
  - apps/ios/BuyLedger/Core/Dependencies/CampaignRepository.swift
  - apps/ios/BuyLedger/Core/Dependencies/NameLookupOperations.swift
  - apps/ios/BuyLedger/Core/Dependencies/CurrencyMetadataServiceError.swift
  - apps/ios/BuyLedger/Features/Settings/Data/SettingsService+Dependency.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewLongContentBaseline.1.png
  - apps/ios/BuyLedgerTests/BiometricAuthClientTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderRepository.swift
  - apps/ios/BuyLedgerTests/BiometricAuthServiceTests.swift
  - apps/ios/BuyLedger/Core/Persistence/BuyLedgerDatabase+Dependency.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests+Support.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+BatchWrites.swift
  - apps/ios/README.md
  - apps/ios/BuyLedger/Features/Campaigns/CampaignGrouping.swift
  - apps/ios/BuyLedgerTests/AppLockFeatureTests.swift
  - apps/ios/BuyLedger/Core/Persistence/CurrencyMetadataPersistence.swift
  - apps/ios/BuyLedgerTests/RuntimeEnvironmentTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+RenameNoOps.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/insightsViewBaseline.1.png
  - apps/ios/BuyLedgerTests/CalendarReminderTests.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests+Rules.swift
  - apps/ios/BuyLedger/Core/Dependencies/PaymentMethodService.swift
  - apps/ios/BuyLedgerTests/RecordDecodingTests.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanScenario+LexicalCases.swift
  - apps/ios/BuyLedger.xcodeproj/project.pbxproj
  - apps/ios/BuyLedger/Features/Settings/Data/SettingsService.swift
  - apps/ios/BuyLedgerTests/TestContainerCreationLock.swift
  - apps/ios/BuyLedger/Core/Networking/ExchangeRateClient.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteViewBaseline.1.png
  - apps/ios/BuyLedger/Features/AISummary/Data/AISummaryService.swift
  - apps/ios/BuyLedger/Core/Persistence/BuyLedgerDatabase.swift
  - apps/ios/BuyLedger/Features/App/Data/BiometricAuthService+Preview.swift
  - apps/ios/BuyLedger/Core/Persistence/CurrencyMetadataPersistenceError.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Merge.swift
  - apps/ios/BuyLedger/Features/App/Data/BiometricAuthService.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestCurrencyMetadataHTTPClient.swift
  - apps/ios/BuyLedger/Features/App/PersistenceFailureFeature.swift
  - apps/ios/BuyLedger/Core/Dependencies/PaymentMethodRepository.swift
  - apps/ios/BuyLedger/Core/Persistence/NameLookupPersistence.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsStore.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteViewRateUnavailable.1.png
  - apps/ios/BuyLedger/Core/Storage/AppConfigurationStoreProtocol.swift
  - apps/ios/BuyLedgerTests/BuyLedgerDatabaseTests+Quarantine.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Concurrency.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestErrorFactory.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditView_合併訂單情境_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/AISummaryServiceTests+Transport.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Writes.swift
  - apps/ios/BuyLedger/Core/Persistence/BuyLedgerDatabase+Preview.swift
  - apps/ios/BuyLedgerTests/CurrencyMetadataServiceTests+Refresh.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignSubgroup.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests.swift
  - apps/ios/BuyLedgerTests/CampaignReminderServiceTests.swift
  - apps/ios/BuyLedgerTests/Mocks/MockAppConfigurationStore.swift
  - apps/ios/BuyLedger/Features/App/AppLockFeature.swift
  - apps/ios/BuyLedgerTests/CampaignFeatureTests.swift
  - apps/ios/BuyLedgerTests/CampaignServiceTests+Delete.swift
  - apps/ios/BuyLedger/App/TelemetryService+Dependency.swift
  - apps/ios/BuyLedger/Core/Dependencies/CalendarReminderClient.swift
  - apps/ios/BuyLedger/Core/Networking/OllamaChatResponse.swift
  - apps/ios/BuyLedgerTests/AISummaryServiceTests.swift
  - apps/ios/BuyLedgerTests/PaymentMethodPersistenceTests.swift
  - apps/ios/BuyLedgerTests/PersistenceRecoveryServiceTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersRegularViewMultiSelectBaseline.1.png
  - apps/ios/BuyLedger/Core/Dependencies/OrderSourceRepository.swift
  - apps/ios/BuyLedger/Core/Persistence/OrderPersistence.swift
  - apps/ios/BuyLedger/App/AppLaunchConfigurator.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsFeature.swift
  - apps/ios/BuyLedger/Core/Networking/OllamaChatRequest.swift
  - apps/ios/BuyLedger/App/TelemetryService.swift
  - apps/ios/BuyLedger/Core/Dependencies/ReconciliationStatusRepository.swift
  - apps/ios/BuyLedger/Core/Storage/PreviewUserDefaultsStore.swift
  - apps/ios/BuyLedgerTests/APIErrorMappingTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Create.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderSourceService+Preview.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewBaseline.1.png
  - apps/ios/BuyLedger/Core/Persistence/PaymentMethodPersistence.swift
  - apps/ios/BuyLedger/Features/Orders/OrderMergeFeature.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewMultiSelectBaseline.1.png
  - apps/ios/BuyLedgerTests/Mocks/MockUserDefaultsStore.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderService+Renames.swift
  - apps/ios/BuyLedgerTests/OrderSourceServiceTests.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestDependencyOverrides.swift
  - apps/ios/BuyLedgerTests/TestSuiteIntegrityTests.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests+Forms.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+WriteFailures.swift
  - apps/ios/BuyLedger/Features/AISummary/Data/AISummaryService+Dependency.swift
  - apps/ios/BuyLedgerTests/ServiceTestValueStrictnessTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceResidueTests+Support.swift
  - apps/ios/BuyLedger/Features/App/RootFeature.swift
  - apps/ios/BuyLedger/Core/Dependencies/PaymentMethodService+Preview.swift
  - apps/ios/BuyLedger/Core/Networking/OllamaClient.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderService+Writes.swift
  - apps/ios/BuyLedger/Features/Quote/QuoteRateFeature.swift
  - apps/ios/BuyLedgerTests/SettingsServiceTests.swift
  - apps/ios/BuyLedgerTests/RootFeatureTests.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests+Syntax.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CampaignReminderService+Dependency.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewMergeContextBaseline.1.png
  - apps/ios/BuyLedgerTests/OrderPersistenceTests+LookupRename.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+MergeFailureMapping.swift
  - apps/ios/BuyLedgerTests/CampaignServiceTests.swift
  - apps/ios/BuyLedger/App/TelemetryService+Preview.swift
  - apps/ios/BuyLedger/Core/Dependencies/CategoryService.swift
  - apps/ios/BuyLedger/Core/Dependencies/TelemetryClient.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/OpenSettingsService.swift
  - apps/ios/BuyLedgerTests/OrderMergeFeatureTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/ExchangeRateService+Dependency.swift
  - apps/ios/BuyLedgerTests/CampaignReminderFailureTests.swift
  - apps/ios/BuyLedger/Features/App/Data/BiometricAuthService+Dependency.swift
  - apps/ios/BuyLedgerTests/OrdersFeatureTests.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanScenario.swift
  - apps/ios/BuyLedger/Core/Persistence/CampaignReminderPersistence.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/fxViewRateFailureBaseline.1.png
  - apps/ios/BuyLedgerTests/OllamaClientTests.swift
  - apps/ios/BuyLedgerTests/CampaignPersistenceTests.swift
  - apps/ios/BuyLedger/Features/Orders/Data/PhotoService.swift
  - apps/ios/BuyLedgerTests/OrderPersistenceTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+RenameSupport.swift
  - apps/ios/BuyLedger/Core/Persistence/LookupRecordRenamer.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Reads.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderService+Dependency.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewBaseline.1.png
  - apps/ios/BuyLedger/Core/Environment/RuntimeEnvironment.swift
  - apps/ios/BuyLedgerTests/QuoteFeatureTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/fxViewBaseline.1.png
  - apps/ios/BuyLedgerTests/ExchangeRateClientTests.swift
  - apps/ios/BuyLedgerTests/SchemaMigrationTests.swift
  - apps/ios/BuyLedger/Features/AISummary/Data/OllamaChatResponse.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/insightsView_一般洞察資料_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/fxView_已載入匯率快照_顯示連線狀態.1.png
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests+Lexing.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/OpenSettingsService+Preview.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanScenario+SharedCases.swift
  - apps/ios/BuyLedgerTests/CategoryServiceTests.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests+Fixtures.swift
  - apps/ios/BuyLedger/Core/Persistence/CampaignPersistence.swift
  - apps/ios/BuyLedger/Core/Dependencies/CurrencyMetadataService+Dependency.swift
  - apps/ios/CLAUDE.md
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteView_沒有可用匯率_顯示錯誤狀態.1.png
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/blBarChart_近三十天資料_捲動停在最新日期.1.png
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/fxView_匯率載入失敗_顯示錯誤橫幅與重試鍵.1.png
  - apps/ios/BuyLedger/Core/Dependencies/CampaignService+Dependency.swift
  - apps/ios/BuyLedger/Core/Dependencies/CurrencyMetadataRepository.swift
  - apps/ios/BuyLedgerTests/PaymentMethodCorrectionFeatureTests.swift
  - apps/ios/BuyLedgerTests/PaymentMethodServiceTests+ApplyEdit.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersFeature.swift
  - apps/ios/BuyLedgerTests/Mocks/MockBuyLedgerDatabase.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/persistenceFailureView_持久化錯誤_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactView_多選模式_顯示勾選與工具列.1.png
  - apps/ios/BuyLedger/Core/Persistence/PersistenceStoreQuarantineClient.swift
  - apps/ios/BuyLedger/Core/Dependencies/CategoryRepository.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests+AlertTiming.swift
  - apps/ios/BuyLedgerTests/CampaignServiceTests+DeleteFailure.swift
  - apps/ios/BuyLedgerTests/CurrencyMetadataServiceTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewLongIdentifierBaseline.1.png
  - apps/ios/BuyLedgerTests/SettingsFeatureTests.swift
  - apps/ios/BuyLedger/Core/Storage/UserDefaultsStore+Dependency.swift
  - apps/ios/BuyLedger/Core/Networking/HTTPClient.swift
  - apps/ios/BuyLedger/Core/Persistence/PersistenceContainer.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CalendarReminderService+Preview.swift
  - apps/ios/BuyLedgerTests/OrderEditFeatureTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+RenameFailures.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderSourceService+Dependency.swift
  - apps/ios/BuyLedger/Core/Dependencies/CampaignService.swift
  - apps/ios/BuyLedger/Core/Storage/UserDefaultsStore.swift
  - apps/ios/BuyLedger/Core/Dependencies/CurrencyMetadataService.swift
  - apps/ios/BuyLedgerTests/CurrencyMetadataServiceTests+SaveFailure.swift
  - apps/ios/BuyLedger/Core/Networking/AppConfiguration.swift
  - apps/ios/BuyLedger/Core/Storage/UserDefaultsStoreProtocol.swift
  - apps/ios/BuyLedgerTests/ExchangeRateServiceTests.swift
  - apps/ios/BuyLedgerTests/OrderEditFocusTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceResidueTests.swift
  - apps/ios/BuyLedger/Core/Persistence/StorageFailureWrapping.swift
  - apps/ios/BuyLedger/Core/Networking/PreviewHTTPClient.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CalendarReminderService.swift
  - apps/ios/BuyLedger/Core/Dependencies/ExchangeRateService+Preview.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditView_長訂單識別碼_顯示短識別碼.1.png
  - apps/ios/BuyLedgerTests/OrderPersistenceTests+LookupRenameFailures.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests+Matching.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderDetailCostBreakdownBaseline.1.png
  - apps/ios/BuyLedger/Features/App/Data/PersistenceRecoveryService+Dependency.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Decoding.swift
  - apps/ios/BuyLedger/Core/Storage/AppConfigurationStore+Dependency.swift
  - apps/ios/BuyLedger/Features/App/Data/PersistenceRecoveryService+Preview.swift
  - apps/ios/BuyLedgerTests/AppConfigurationTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Renames.swift
  - apps/ios/BuyLedgerTests/CampaignServiceTests+SaveFailure.swift
  - apps/ios/BuyLedger/Core/Dependencies/CategoryService+Preview.swift
  - apps/ios/BuyLedger/Core/Dependencies/ExchangeRateService.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CampaignReminderService+Preview.swift
  - apps/ios/BuyLedger/Core/Dependencies/ReconciliationStatusService+Dependency.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/dashboardView_一般儀表板資料_符合基準圖.1.png
  - apps/ios/BuyLedger.xctestplan
  - apps/ios/BuyLedger/Core/Dependencies/PhotoImportResult.swift
  - apps/ios/BuyLedger/Features/Lookups/PaymentMethodCorrectionFeature.swift
  - apps/ios/BuyLedgerTests/BuyLedgerDatabaseTests+WriteFailures.swift
  - apps/ios/BuyLedgerTests/StorageFailureWrappingTests.swift
  - apps/ios/BuyLedger/Features/FX/FxFeature.swift
  - apps/ios/BuyLedger/Core/Networking/ExchangeRateEndpoint.swift
  - apps/ios/BuyLedgerTests/SettingsStoreTests.swift
  - apps/ios/BuyLedgerTests/CampaignServiceTests+Decoding.swift
  - apps/ios/BuyLedger/Core/Networking/HTTPClient+Dependency.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/OpenSettingsService+Dependency.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CampaignReminderService.swift
  - apps/ios/BuyLedger/Features/Orders/OrderEditFeature.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CampaignReminderLink.swift
  - apps/ios/BuyLedgerTests/CurrencyMetadataCacheTests.swift
-->

---
### Requirement: Domain persistence errors preserve semantic failures

A feature whose service has semantic failures SHALL name its domain error after the feature. OrderService SHALL throw OrderError with identifierCollision(id:) when createOrder or mergeOrders finds an existing order identifier. Storage failures in the OrderService operations that throw OrderError SHALL use the storage(PersistenceError) case of OrderError, and OrderError SHALL conform to the storage-failure wrapping protocol through that case so that the database write can wrap its own save failure. OrderError SHALL NOT conform to Equatable, and its identifier collision case SHALL keep carrying the identifier that explains the failure.

In the app, OrderService SHALL read and write only SwiftData: it repeats the writes that the shared database has already committed, and it provides the order read that the data migration compares with the shared database. It SHALL NOT compare a write with the content that the caller read. A write that is based on outdated content is rejected by the shared database before it reaches OrderService, as defined by `shared-ledger-database`. An order save that is based on outdated content SHALL report a conflict that carries the current order and its photos, or no order when the order was deleted. A status update SHALL report a conflict that carries the current orders when an order was merged in the meantime, and a merge SHALL report the current content of its sources when a source order changed or was deleted.

A service without semantic failures SHALL throw the shared PersistenceError directly rather than a feature-named wrapper. LookupService is such a service: its payment method edit selects the affected orders from storage inside its own transaction, so no caller-supplied order identifier can be missing, and every failure it reports is a storage failure.

#### Scenario: Duplicate order creation remains a semantic error

- **GIVEN** an order with identifier order-001 already exists
- **WHEN** OrderService.createOrder receives another order with identifier order-001
- **THEN** the service throws OrderError.identifierCollision(id: "order-001")
- **AND** the existing record is not overwritten

#### Scenario: A domain write exposes a mapped storage failure

- **WHEN** a save fails during an OrderService write
- **THEN** the service throws OrderError with storage(PersistenceError.saveFailed) carrying the bridged source error
- **AND** the failed transaction's context is discarded without reaching the store

##### Example: Order save failure

- **GIVEN** SwiftData rejects saving an order because a relationship exceeds its maximum count
- **WHEN** `OrderService.createOrder` attempts the save
- **THEN** it throws `OrderError.storage(.saveFailed(underlying:))` whose underlying error has the same domain and code as the reported error
- **AND** a later fetch does not return the order

#### Scenario: A payment method edit reports storage failures directly

- **WHEN** a save fails during LookupService.applyPaymentMethodEdit
- **THEN** the service throws PersistenceError.saveFailed carrying the bridged source error
- **AND** neither the payment method nor any order from that transaction reaches the store

#### Scenario: A save conflict remains a semantic error

- **GIVEN** an order with identifier `order-001` that was changed after the caller read it
- **WHEN** `OrderRepository.saveOrder` receives new content with the content read earlier as its base
- **THEN** the operation succeeds with the outcome conflict, which carries the stored order and its photos
- **AND** the stored order is unchanged

#### Scenario: A save of a deleted order remains a semantic error

- **GIVEN** an order with identifier `order-001` that was deleted after the caller read it
- **WHEN** `OrderRepository.saveOrder` receives new content with the content read earlier as its base
- **THEN** the operation succeeds with the outcome conflict, which carries no current order
- **AND** no order with identifier `order-001` exists

---
### Requirement: Currency metadata preserves cache and API error categories

CurrencyMetadataService SHALL read and write the currency cache of the shared database. It SHALL throw CurrencyMetadataServiceError.persistence(.emptyCodeList) when a refresh receives an empty code list and SHALL leave existing cached codes unchanged. Other cache fetch and save failures SHALL use CurrencyMetadataPersistenceError.storage(PersistenceError). CurrencyMetadataService SHALL use CurrencyMetadataServiceError to distinguish api(APIError) from persistence(CurrencyMetadataPersistenceError). Neither error type SHALL conform to Equatable.

#### Scenario: An empty code list does not clear an existing cache

- **GIVEN** the cache contains TWD and USD and is older than the refresh interval
- **WHEN** CurrencyMetadataService.refreshIfStale receives an empty code list from the exchange rate API
- **THEN** the service throws CurrencyMetadataServiceError.persistence(.emptyCodeList)
- **AND** the cache still contains TWD and USD

#### Scenario: An API failure is not classified as persistence failure

- **WHEN** CurrencyMetadataService cannot fetch supported codes because the HTTP client throws a transport failure
- **THEN** the service throws CurrencyMetadataServiceError.api carrying that transport failure

#### Scenario: A cache failure is not classified as an API failure

- **WHEN** CurrencyMetadataService cannot read or write the currency cache of the shared database
- **THEN** the service throws CurrencyMetadataServiceError.persistence with the corresponding CurrencyMetadataPersistenceError

##### Example: Cache save failure

- **GIVEN** the cache contains TWD and USD and is stale, and the shared database rejects the new currency codes
- **WHEN** `CurrencyMetadataService.refreshIfStale` writes the fetched codes
- **THEN** it throws `CurrencyMetadataServiceError.persistence(.storage(.saveFailed(underlying:)))` whose underlying error is the failure that the shared database reported
- **AND** the cache still contains TWD and USD

---
### Requirement: Persistence boundaries use complete typed throws contracts

Every throwing database operation (including the database's store quarantine operation), PersistenceContainer throwing helper, and service closure SHALL declare a concrete typed throws contract that includes every error the boundary can emit. Raw SwiftData and Foundation errors SHALL NOT escape those boundaries as the thrown error type; a wrapped source error carried under an underlying label is not an escape, because the caller still receives the declared typed error. Service closures that only use one persistence domain SHALL use the corresponding concrete typed error; a service that combines API and persistence operations SHALL use a concrete wrapper for the complete union. The database write operation SHALL be generic over a failure type that can wrap PersistenceError, so that the caller's typed error is preserved through the transaction.

#### Scenario: A persistence-only service exposes the persistence error type

- **WHEN** a caller invokes an OrderService operation that only performs database transactions
- **THEN** the operation signature exposes PersistenceError or OrderError
- **AND** the operation does not expose any Error

##### Example: Fetching orders through the service

- **GIVEN** the database read inside `OrderService.fetchOrders` throws `PersistenceError.fetchFailed(underlying:)`
- **WHEN** a caller invokes `OrderService.fetchOrders`
- **THEN** its typed signature remains `throws(PersistenceError)`

#### Scenario: A combined service exposes its complete error union

- **WHEN** a caller invokes CurrencyMetadataService.refreshIfStale
- **THEN** the operation signature exposes CurrencyMetadataServiceError
- **AND** the caller can distinguish API and persistence cases without inspecting an untyped error

##### Example: Distinguishing API and cache failures

- **GIVEN** the API can throw `.api` and the cache can throw `.persistence`
- **WHEN** the caller invokes `refreshIfStale`
- **THEN** the caller can pattern-match both cases on `CurrencyMetadataServiceError`

#### Scenario: Raw framework errors stop at the persistence boundary

- **WHEN** SwiftData or Foundation throws an error inside a persistence operation
- **THEN** the public operation throws one of its declared typed error cases
- **AND** the raw framework error reaches the caller only as the bridged underlying value of that typed case

##### Example: Foundation save error

- **GIVEN** Foundation reports a permission-denied error while writing a store file
- **WHEN** the quarantine operation handles the failure
- **THEN** it throws `PersistenceRecoveryError.fileMoveFailed` with the file name and that bridged error




---
### Requirement: Store quarantine uses a separate typed recovery error

The database's store quarantine operation SHALL use PersistenceRecoveryError with directoryResolutionFailed, directoryCreationFailed, and fileMoveFailed(fileName:) cases, each carrying the bridged source error under an underlying label whose type is constrained to Error and Sendable. PersistenceRecoveryError SHALL NOT conform to Equatable. The operation SHALL return nil and SHALL NOT create a recovery directory when no known store file exists. The database's quarantine operation SHALL perform the move for the production store location and SHALL return nil without touching the file system for an in-memory database. PersistenceRecoveryError SHALL keep conforming to LocalizedError because its description is shown in the persistence failure screen, and that description SHALL be the localized description of the source error, preceded by the file name when a store file could not be moved.

#### Scenario: No store files require no recovery directory

- **GIVEN** a database whose store location is a directory that contains none of the known store files
- **WHEN** the database's quarantine operation runs
- **THEN** the operation returns nil
- **AND** no recovery directory is created inside that directory

#### Scenario: A file move failure identifies the file

- **WHEN** moving a known store file fails
- **THEN** the operation throws PersistenceRecoveryError.fileMoveFailed with that file name and the bridged source error

##### Example: Store sidecar cannot move

- **GIVEN** `BuyLedger.store-wal` cannot be moved and reports a permission-denied error
- **WHEN** quarantine processes the sidecar
- **THEN** it throws `PersistenceRecoveryError.fileMoveFailed(fileName: "BuyLedger.store-wal", underlying:)` whose underlying error has the same domain and code as the reported error

#### Scenario: Application Support resolution failure is classified as recovery failure

- **WHEN** the production database's quarantine operation cannot resolve the Application Support directory
- **THEN** it throws PersistenceRecoveryError.directoryResolutionFailed carrying the bridged source error

##### Example: Application Support lookup fails

- **GIVEN** FileManager reports a no-such-file error
- **WHEN** the production database resolves Application Support for quarantine
- **THEN** it throws `PersistenceRecoveryError.directoryResolutionFailed(underlying:)` whose underlying error has the same domain and code as the reported error

#### Scenario: An in-memory database has nothing to quarantine

- **WHEN** the quarantine operation runs on a database backed by an in-memory container
- **THEN** it returns nil
- **AND** no directory is resolved, created, or moved

#### Scenario: The failure screen still shows a readable reason

- **WHEN** the persistence failure screen reports a recovery failure
- **THEN** the shown text is the localized description of the source error, and it starts with the file name when a store file could not be moved




---
### Requirement: Typed error conversion preserves existing data safety behavior

Typed error conversion SHALL preserve successful persistence behavior, existing semantic error behavior, cache protection, and transaction discard behavior. The conversion SHALL NOT change schema, migration, store location, ordering, upsert semantics, cascade updates, deletion semantics, or seed semantics.

#### Scenario: A failed transactional write leaves no pending mutation

- **WHEN** a database write fails inside its transaction body or during save
- **THEN** the transaction's context is discarded before the typed error is thrown
- **AND** a later fetch does not observe the failed pending mutation
- **AND** a later write to the same entity does not persist the failed mutation

##### Example: Payment method edit is discarded

- **GIVEN** an edit changes a payment method and its orders, then SwiftData rejects the save because a relationship exceeds its maximum count
- **WHEN** `LookupService.applyPaymentMethodEdit` fails
- **THEN** the typed storage error is thrown after the transaction's context is discarded
- **AND** a later fetch sees the original payment method and orders

#### Scenario: Successful persistence behavior remains unchanged

- **WHEN** a persistence operation succeeds
- **THEN** it returns the same values and applies the same data changes as before the error contract change
- **AND** no schema or migration behavior changes

##### Example: Successful order update

- **GIVEN** an existing order is updated with valid values
- **WHEN** `OrderService.saveOrder` succeeds
- **THEN** a later fetch returns the updated order with the same ordering and schema behavior




---
### Requirement: Unparsable stored raw values fail the read

A persistence record SHALL NOT substitute a default domain value when a stored raw value does not match any known case. When OrderRecord cannot resolve its stored payment receipt status, or CampaignRecord cannot resolve its stored campaign status, the conversion SHALL throw PersistenceError.fetchFailed and the enclosing read SHALL fail with that error.

The thrown error SHALL carry a dedicated record decoding error as its underlying value. That decoding error SHALL conform to Error and Sendable and SHALL carry four string values: the record type name, the identifier of the record that failed, the field name whose raw value could not be resolved, and the unresolved raw value itself. Because the application defines it, it SHALL be carried as the underlying value without being bridged to NSError, so that a caller can read those four values directly. PersistenceError SHALL NOT gain a new case for this failure.

#### Scenario: An unknown payment receipt status fails the read

- **GIVEN** a stored order row whose payment receipt status raw value matches no known case
- **WHEN** a caller fetches orders
- **THEN** the fetch throws PersistenceError.fetchFailed whose underlying value is the record decoding error
- **AND** that decoding error names the order record type, the identifier of that order, the payment receipt status field, and the unresolved raw value
- **AND** no order is returned with a substituted pending status

##### Example: Order row with a retired status string

- **GIVEN** an order row with identifier `order-001` stores `"legacy-status"` as its payment receipt status
- **WHEN** `OrderService.fetchOrders` performs the fetch
- **THEN** it throws `PersistenceError.fetchFailed` whose underlying decoding error carries record type `"OrderRecord"`, identifier `"order-001"`, field `"paymentReceiptStatus"`, and raw value `"legacy-status"`

#### Scenario: An unknown campaign status fails the read

- **GIVEN** a stored campaign row whose status raw value matches no known case
- **WHEN** a caller fetches campaigns
- **THEN** the fetch throws PersistenceError.fetchFailed whose underlying value is the record decoding error
- **AND** that decoding error names the campaign record type, the identifier of that campaign, the status field, and the unresolved raw value
- **AND** no campaign is returned with a substituted ongoing status

#### Scenario: Known raw values convert unchanged

- **WHEN** every stored raw value in a row matches a known case
- **THEN** the conversion returns the same domain value as before this change

##### Example: conversion outcome by stored raw value

| Stored raw value | Result |
| ---------------- | ------ |
| `"pending"` | converts to the pending case |
| `"received"` | converts to the received case |
| `"legacy-status"` | read throws `PersistenceError.fetchFailed` carrying the decoding error |
| `""` | read throws `PersistenceError.fetchFailed` carrying the decoding error |

<!-- @trace
source: service-database-layer-alignment
updated: 2026-09-30
code:
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/dashboardViewBaseline.1.png
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactView_長內容訂單清單_避免撐寬版面.1.png
  - apps/ios/BuyLedger/Core/Dependencies/OrderService+Reads.swift
  - apps/ios/BuyLedgerTests/AppConfigurationStoreTests.swift
  - apps/ios/BuyLedgerTests/PersistenceRecoveryTests.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupItemOperations.swift
  - apps/ios/BuyLedgerTests/SnapshotTests.swift
  - apps/ios/BuyLedger/Core/Persistence/OrderPersistenceError.swift
  - apps/ios/BuyLedger/Core/Persistence/PersistenceRecoveryError.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestPhotoCache.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditView_一般既有訂單_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/Mocks/MockURLProtocol.swift
  - apps/ios/BuyLedger/Core/Dependencies/OpenSettingsClient.swift
  - apps/ios/BuyLedger/App/BuyLedgerApp.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestSettingsStore.swift
  - apps/ios/BuyLedger/Features/Orders/Data/PhotoService+Dependency.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanScenario+BoundaryCases.swift
  - apps/ios/BuyLedger/Core/Storage/AppConfigurationStore.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanScenario+TestValueCases.swift
  - apps/ios/BuyLedger/Features/Settings/Data/SettingsService+Preview.swift
  - apps/ios/BuyLedger/Core/Dependencies/ReconciliationStatusService.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignDateSection.swift
  - apps/ios/BuyLedger/Resources/Config.example.xcconfig
  - apps/ios/BuyLedgerTests/HTTPClientTests.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CalendarReminderService+Dependency.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestFirstReadGate.swift
  - apps/ios/BuyLedger/Core/Dependencies/CampaignService+Preview.swift
  - apps/ios/BuyLedgerTests/PersistenceFailureFeatureTests.swift
  - apps/ios/BuyLedgerTests/UserDefaultsStoreTests.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestHarness.swift
  - apps/ios/BuyLedger/Core/Networking/HTTPClientProtocol.swift
  - apps/ios/BuyLedger/Features/AISummary/Data/AISummaryService+Preview.swift
  - apps/ios/BuyLedgerTests/Mocks/MockHTTPClient.swift
  - apps/ios/BuyLedger/Core/Persistence/BuyLedgerDatabaseProtocol.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/persistenceFailureViewBaseline.1.png
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/CampaignReminderRepository.swift
  - apps/ios/BuyLedgerTests/PaymentMethodServiceTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/CategoryService+Dependency.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupManagementFeature.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactView_一般訂單清單_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderDetailView_成本明細內容_符合基準圖.1.png
  - apps/ios/BuyLedger/Features/AISummary/Data/OllamaChatRequest.swift
  - apps/ios/BuyLedgerTests/BuyLedgerDatabaseTests.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanScenario+DependencyCases.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests+Scanner.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests+PaymentMethodCorrection.swift
  - apps/ios/BuyLedgerTests/NameLookupPersistenceTests.swift
  - apps/ios/BuyLedgerTests/OrdersLoadStateTests.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignFeature.swift
  - apps/ios/BuyLedger/Core/Persistence/PaymentMethodPersistenceError.swift
  - apps/ios/BuyLedgerTests/AISummaryFeatureTests.swift
  - apps/ios/BuyLedger/Features/AISummary/AISummaryFeature.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestCurrencyMetadataConfigurationStore.swift
  - apps/ios/BuyLedger/Core/Dependencies/ReconciliationStatusService+Preview.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests+Failures.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CalendarReminderError.swift
  - apps/ios/BuyLedgerTests/OrderPersistence+LookupTesting.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestStubs.swift
  - apps/ios/BuyLedger/Features/Orders/Data/PhotoImportResult.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteView_非零試算輸入_顯示成本與建議售價.1.png
  - apps/ios/BuyLedger/Core/Dependencies/PaymentMethodService+Dependency.swift
  - apps/ios/BuyLedgerTests/ReconciliationStatusServiceTests.swift
  - apps/ios/BuyLedger/Features/Orders/Data/PhotoService+Preview.swift
  - apps/ios/BuyLedgerTests/FxFeatureTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderService+Preview.swift
  - apps/ios/BuyLedger/Core/Persistence/PersistenceError.swift
  - apps/ios/BuyLedger/Core/Dependencies/BiometricAuthClient.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestLoadSource.swift
  - apps/ios/BuyLedgerTests/BuyLedgerDatabaseTests+Preview.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderSourceService.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/blBarChartThirtyDaysBaseline.1.png
  - apps/ios/BuyLedger/Core/Dependencies/CurrencyMetadataService+Preview.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersView_寬版多選模式_顯示選取列.1.png
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests+TestValueRules.swift
  - apps/ios/BuyLedgerTests/ResidueProbeModels.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderService.swift
  - apps/ios/BuyLedger/Core/Dependencies/PhotoClient.swift
  - apps/ios/BuyLedger/Core/Storage/PreviewAppConfigurationStore.swift
  - apps/ios/BuyLedger/Features/App/Data/PersistenceRecoveryService.swift
  - apps/ios/BuyLedger/Core/Dependencies/CampaignRepository.swift
  - apps/ios/BuyLedger/Core/Dependencies/NameLookupOperations.swift
  - apps/ios/BuyLedger/Core/Dependencies/CurrencyMetadataServiceError.swift
  - apps/ios/BuyLedger/Features/Settings/Data/SettingsService+Dependency.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewLongContentBaseline.1.png
  - apps/ios/BuyLedgerTests/BiometricAuthClientTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderRepository.swift
  - apps/ios/BuyLedgerTests/BiometricAuthServiceTests.swift
  - apps/ios/BuyLedger/Core/Persistence/BuyLedgerDatabase+Dependency.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests+Support.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+BatchWrites.swift
  - apps/ios/README.md
  - apps/ios/BuyLedger/Features/Campaigns/CampaignGrouping.swift
  - apps/ios/BuyLedgerTests/AppLockFeatureTests.swift
  - apps/ios/BuyLedger/Core/Persistence/CurrencyMetadataPersistence.swift
  - apps/ios/BuyLedgerTests/RuntimeEnvironmentTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+RenameNoOps.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/insightsViewBaseline.1.png
  - apps/ios/BuyLedgerTests/CalendarReminderTests.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests+Rules.swift
  - apps/ios/BuyLedger/Core/Dependencies/PaymentMethodService.swift
  - apps/ios/BuyLedgerTests/RecordDecodingTests.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanScenario+LexicalCases.swift
  - apps/ios/BuyLedger.xcodeproj/project.pbxproj
  - apps/ios/BuyLedger/Features/Settings/Data/SettingsService.swift
  - apps/ios/BuyLedgerTests/TestContainerCreationLock.swift
  - apps/ios/BuyLedger/Core/Networking/ExchangeRateClient.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteViewBaseline.1.png
  - apps/ios/BuyLedger/Features/AISummary/Data/AISummaryService.swift
  - apps/ios/BuyLedger/Core/Persistence/BuyLedgerDatabase.swift
  - apps/ios/BuyLedger/Features/App/Data/BiometricAuthService+Preview.swift
  - apps/ios/BuyLedger/Core/Persistence/CurrencyMetadataPersistenceError.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Merge.swift
  - apps/ios/BuyLedger/Features/App/Data/BiometricAuthService.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestCurrencyMetadataHTTPClient.swift
  - apps/ios/BuyLedger/Features/App/PersistenceFailureFeature.swift
  - apps/ios/BuyLedger/Core/Dependencies/PaymentMethodRepository.swift
  - apps/ios/BuyLedger/Core/Persistence/NameLookupPersistence.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsStore.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteViewRateUnavailable.1.png
  - apps/ios/BuyLedger/Core/Storage/AppConfigurationStoreProtocol.swift
  - apps/ios/BuyLedgerTests/BuyLedgerDatabaseTests+Quarantine.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Concurrency.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestErrorFactory.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditView_合併訂單情境_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/AISummaryServiceTests+Transport.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Writes.swift
  - apps/ios/BuyLedger/Core/Persistence/BuyLedgerDatabase+Preview.swift
  - apps/ios/BuyLedgerTests/CurrencyMetadataServiceTests+Refresh.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignSubgroup.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests.swift
  - apps/ios/BuyLedgerTests/CampaignReminderServiceTests.swift
  - apps/ios/BuyLedgerTests/Mocks/MockAppConfigurationStore.swift
  - apps/ios/BuyLedger/Features/App/AppLockFeature.swift
  - apps/ios/BuyLedgerTests/CampaignFeatureTests.swift
  - apps/ios/BuyLedgerTests/CampaignServiceTests+Delete.swift
  - apps/ios/BuyLedger/App/TelemetryService+Dependency.swift
  - apps/ios/BuyLedger/Core/Dependencies/CalendarReminderClient.swift
  - apps/ios/BuyLedger/Core/Networking/OllamaChatResponse.swift
  - apps/ios/BuyLedgerTests/AISummaryServiceTests.swift
  - apps/ios/BuyLedgerTests/PaymentMethodPersistenceTests.swift
  - apps/ios/BuyLedgerTests/PersistenceRecoveryServiceTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersRegularViewMultiSelectBaseline.1.png
  - apps/ios/BuyLedger/Core/Dependencies/OrderSourceRepository.swift
  - apps/ios/BuyLedger/Core/Persistence/OrderPersistence.swift
  - apps/ios/BuyLedger/App/AppLaunchConfigurator.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsFeature.swift
  - apps/ios/BuyLedger/Core/Networking/OllamaChatRequest.swift
  - apps/ios/BuyLedger/App/TelemetryService.swift
  - apps/ios/BuyLedger/Core/Dependencies/ReconciliationStatusRepository.swift
  - apps/ios/BuyLedger/Core/Storage/PreviewUserDefaultsStore.swift
  - apps/ios/BuyLedgerTests/APIErrorMappingTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Create.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderSourceService+Preview.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewBaseline.1.png
  - apps/ios/BuyLedger/Core/Persistence/PaymentMethodPersistence.swift
  - apps/ios/BuyLedger/Features/Orders/OrderMergeFeature.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewMultiSelectBaseline.1.png
  - apps/ios/BuyLedgerTests/Mocks/MockUserDefaultsStore.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderService+Renames.swift
  - apps/ios/BuyLedgerTests/OrderSourceServiceTests.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestDependencyOverrides.swift
  - apps/ios/BuyLedgerTests/TestSuiteIntegrityTests.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests+Forms.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+WriteFailures.swift
  - apps/ios/BuyLedger/Features/AISummary/Data/AISummaryService+Dependency.swift
  - apps/ios/BuyLedgerTests/ServiceTestValueStrictnessTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceResidueTests+Support.swift
  - apps/ios/BuyLedger/Features/App/RootFeature.swift
  - apps/ios/BuyLedger/Core/Dependencies/PaymentMethodService+Preview.swift
  - apps/ios/BuyLedger/Core/Networking/OllamaClient.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderService+Writes.swift
  - apps/ios/BuyLedger/Features/Quote/QuoteRateFeature.swift
  - apps/ios/BuyLedgerTests/SettingsServiceTests.swift
  - apps/ios/BuyLedgerTests/RootFeatureTests.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests+Syntax.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CampaignReminderService+Dependency.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewMergeContextBaseline.1.png
  - apps/ios/BuyLedgerTests/OrderPersistenceTests+LookupRename.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+MergeFailureMapping.swift
  - apps/ios/BuyLedgerTests/CampaignServiceTests.swift
  - apps/ios/BuyLedger/App/TelemetryService+Preview.swift
  - apps/ios/BuyLedger/Core/Dependencies/CategoryService.swift
  - apps/ios/BuyLedger/Core/Dependencies/TelemetryClient.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/OpenSettingsService.swift
  - apps/ios/BuyLedgerTests/OrderMergeFeatureTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/ExchangeRateService+Dependency.swift
  - apps/ios/BuyLedgerTests/CampaignReminderFailureTests.swift
  - apps/ios/BuyLedger/Features/App/Data/BiometricAuthService+Dependency.swift
  - apps/ios/BuyLedgerTests/OrdersFeatureTests.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanScenario.swift
  - apps/ios/BuyLedger/Core/Persistence/CampaignReminderPersistence.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/fxViewRateFailureBaseline.1.png
  - apps/ios/BuyLedgerTests/OllamaClientTests.swift
  - apps/ios/BuyLedgerTests/CampaignPersistenceTests.swift
  - apps/ios/BuyLedger/Features/Orders/Data/PhotoService.swift
  - apps/ios/BuyLedgerTests/OrderPersistenceTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+RenameSupport.swift
  - apps/ios/BuyLedger/Core/Persistence/LookupRecordRenamer.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Reads.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderService+Dependency.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewBaseline.1.png
  - apps/ios/BuyLedger/Core/Environment/RuntimeEnvironment.swift
  - apps/ios/BuyLedgerTests/QuoteFeatureTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/fxViewBaseline.1.png
  - apps/ios/BuyLedgerTests/ExchangeRateClientTests.swift
  - apps/ios/BuyLedgerTests/SchemaMigrationTests.swift
  - apps/ios/BuyLedger/Features/AISummary/Data/OllamaChatResponse.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/insightsView_一般洞察資料_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/fxView_已載入匯率快照_顯示連線狀態.1.png
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests+Lexing.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/OpenSettingsService+Preview.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanScenario+SharedCases.swift
  - apps/ios/BuyLedgerTests/CategoryServiceTests.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests+Fixtures.swift
  - apps/ios/BuyLedger/Core/Persistence/CampaignPersistence.swift
  - apps/ios/BuyLedger/Core/Dependencies/CurrencyMetadataService+Dependency.swift
  - apps/ios/CLAUDE.md
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteView_沒有可用匯率_顯示錯誤狀態.1.png
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/blBarChart_近三十天資料_捲動停在最新日期.1.png
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/fxView_匯率載入失敗_顯示錯誤橫幅與重試鍵.1.png
  - apps/ios/BuyLedger/Core/Dependencies/CampaignService+Dependency.swift
  - apps/ios/BuyLedger/Core/Dependencies/CurrencyMetadataRepository.swift
  - apps/ios/BuyLedgerTests/PaymentMethodCorrectionFeatureTests.swift
  - apps/ios/BuyLedgerTests/PaymentMethodServiceTests+ApplyEdit.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersFeature.swift
  - apps/ios/BuyLedgerTests/Mocks/MockBuyLedgerDatabase.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/persistenceFailureView_持久化錯誤_符合基準圖.1.png
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactView_多選模式_顯示勾選與工具列.1.png
  - apps/ios/BuyLedger/Core/Persistence/PersistenceStoreQuarantineClient.swift
  - apps/ios/BuyLedger/Core/Dependencies/CategoryRepository.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests+AlertTiming.swift
  - apps/ios/BuyLedgerTests/CampaignServiceTests+DeleteFailure.swift
  - apps/ios/BuyLedgerTests/CurrencyMetadataServiceTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewLongIdentifierBaseline.1.png
  - apps/ios/BuyLedgerTests/SettingsFeatureTests.swift
  - apps/ios/BuyLedger/Core/Storage/UserDefaultsStore+Dependency.swift
  - apps/ios/BuyLedger/Core/Networking/HTTPClient.swift
  - apps/ios/BuyLedger/Core/Persistence/PersistenceContainer.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CalendarReminderService+Preview.swift
  - apps/ios/BuyLedgerTests/OrderEditFeatureTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+RenameFailures.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderSourceService+Dependency.swift
  - apps/ios/BuyLedger/Core/Dependencies/CampaignService.swift
  - apps/ios/BuyLedger/Core/Storage/UserDefaultsStore.swift
  - apps/ios/BuyLedger/Core/Dependencies/CurrencyMetadataService.swift
  - apps/ios/BuyLedgerTests/CurrencyMetadataServiceTests+SaveFailure.swift
  - apps/ios/BuyLedger/Core/Networking/AppConfiguration.swift
  - apps/ios/BuyLedger/Core/Storage/UserDefaultsStoreProtocol.swift
  - apps/ios/BuyLedgerTests/ExchangeRateServiceTests.swift
  - apps/ios/BuyLedgerTests/OrderEditFocusTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceResidueTests.swift
  - apps/ios/BuyLedger/Core/Persistence/StorageFailureWrapping.swift
  - apps/ios/BuyLedger/Core/Networking/PreviewHTTPClient.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CalendarReminderService.swift
  - apps/ios/BuyLedger/Core/Dependencies/ExchangeRateService+Preview.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditView_長訂單識別碼_顯示短識別碼.1.png
  - apps/ios/BuyLedgerTests/OrderPersistenceTests+LookupRenameFailures.swift
  - apps/ios/BuyLedgerTests/DependencyConventionScanTests+Matching.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderDetailCostBreakdownBaseline.1.png
  - apps/ios/BuyLedger/Features/App/Data/PersistenceRecoveryService+Dependency.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Decoding.swift
  - apps/ios/BuyLedger/Core/Storage/AppConfigurationStore+Dependency.swift
  - apps/ios/BuyLedger/Features/App/Data/PersistenceRecoveryService+Preview.swift
  - apps/ios/BuyLedgerTests/AppConfigurationTests.swift
  - apps/ios/BuyLedgerTests/OrderServiceTests+Renames.swift
  - apps/ios/BuyLedgerTests/CampaignServiceTests+SaveFailure.swift
  - apps/ios/BuyLedger/Core/Dependencies/CategoryService+Preview.swift
  - apps/ios/BuyLedger/Core/Dependencies/ExchangeRateService.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CampaignReminderService+Preview.swift
  - apps/ios/BuyLedger/Core/Dependencies/ReconciliationStatusService+Dependency.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/dashboardView_一般儀表板資料_符合基準圖.1.png
  - apps/ios/BuyLedger.xctestplan
  - apps/ios/BuyLedger/Core/Dependencies/PhotoImportResult.swift
  - apps/ios/BuyLedger/Features/Lookups/PaymentMethodCorrectionFeature.swift
  - apps/ios/BuyLedgerTests/BuyLedgerDatabaseTests+WriteFailures.swift
  - apps/ios/BuyLedgerTests/StorageFailureWrappingTests.swift
  - apps/ios/BuyLedger/Features/FX/FxFeature.swift
  - apps/ios/BuyLedger/Core/Networking/ExchangeRateEndpoint.swift
  - apps/ios/BuyLedgerTests/SettingsStoreTests.swift
  - apps/ios/BuyLedgerTests/CampaignServiceTests+Decoding.swift
  - apps/ios/BuyLedger/Core/Networking/HTTPClient+Dependency.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/OpenSettingsService+Dependency.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CampaignReminderService.swift
  - apps/ios/BuyLedger/Features/Orders/OrderEditFeature.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CampaignReminderLink.swift
  - apps/ios/BuyLedgerTests/CurrencyMetadataCacheTests.swift
-->
