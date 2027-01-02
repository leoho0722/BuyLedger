# api-key-handling Specification

## Purpose

TBD - created by archiving change 'api-key-exposure-mitigation'. Update Purpose after archive.

## Requirements

### Requirement: Credentials travel in headers, not in the URL

A request SHALL carry its credential in a request header. A credential SHALL NOT appear in a URL path or query string, because URLs are recorded by the system's network logging, retained by intermediaries, and are more likely to be copied out when reporting a problem. This holds regardless of who can obtain the product, because the leak path is the URL itself rather than the binary. An App Check token and the credential of an AI provider, whether an access token or an API key, are both credentials in this sense.

#### Scenario: A backend request carries its token in a header

- **WHEN** a request is made to the BuyLedger backend
- **THEN** the App Check token is sent as a request header and the request URL contains no credential

#### Scenario: A summary request carries the provider credential in a header

- **WHEN** a summary is requested from the AI provider
- **THEN** the credential is sent as a request header and the request URL contains no credential

#### Scenario: No request path embeds a credential

- **WHEN** the request construction sites are inspected
- **THEN** none interpolates a credential into a URL path or query string

---
### Requirement: Credentials never reach logs, messages, or diagnostics

A credential SHALL NOT be written to a log, an error message, a crash diagnostic, or any other output that outlives the request. This applies to the credential itself and to any value containing it, such as a fully composed request URL.

#### Scenario: No output site can carry a credential

- **WHEN** the logging, error construction, and diagnostic sites are inspected
- **THEN** none interpolates a credential or a value containing one


<!-- @trace
source: api-key-exposure-mitigation
updated: 2026-08-15
code:
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Images/BLPhotoViewer.swift
  - apps/ios/BuyLedgerTests/SchemaMigrationTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Badges/BLBadge.swift
  - apps/ios/BuyLedger/Core/Dependencies/ReconciliationStatusRepository.swift
  - apps/ios/BuyLedger/Features/App/RootTabLayout.swift
  - apps/ios/BuyLedger/Features/App/RootFeature.swift
  - shared/data-model/schema/LedgerCustomer.yaml
  - apps/ios/BuyLedger/Core/Dependencies/PhotoClient.swift
  - apps/ios/BuyLedger/Core/Domain/FxRateSnapshot.swift
  - apps/ios/BuyLedger/App/BuyLedgerApp.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLTypography.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLSparkline.swift
  - apps/ios/BuyLedger/Core/Networking/AppConfiguration.swift
  - apps/ios/BuyLedger/Shared/Extensions/Bundle+Extensions.swift
  - apps/ios/BuyLedger/Core/Testing/BLUITestDependencyOverrides.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsSnapshot.swift
  - apps/ios/BuyLedgerUITests/Screens/RootNavigationScreen.swift
  - apps/ios/BuyLedger/Core/Persistence/PaymentMethodRecord.swift
  - shared/data-model/fixtures/expected/kotlin/SampleSequence.kt
  - shared/data-model/schema/Money.yaml
  - apps/ios/BuyLedgerUITests/Support/Scrolling.swift
  - apps/ios/BuyLedger/Shared/Extensions/Color+Extensions.swift
  - apps/ios/BuyLedger/Features/App/RootView.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/States/DelayedProgressView.swift
  - apps/ios/BuyLedgerTests/LayerBoundaryTests.swift
  - shared/data-model/fixtures/expected/swift/SampleReceipt.generated.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/ViewModifiers/BLTypographyModifier.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrder.swift
  - apps/ios/BuyLedgerTests/CampaignFeatureTests.swift
  - apps/ios/BuyLedgerTests/DashboardStatsTests.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/CurrencyCode.generated.swift
  - apps/ios/BuyLedgerTests/OrdersBatchOperationsTests.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/Campaign.generated.swift
  - apps/ios/BuyLedger/Core/Networking/APIError.swift
  - apps/ios/BuyLedger/Resources/PrivacyInfo.xcprivacy
  - shared/data-model/schema/CurrencyCode.yaml
  - AGENTS.md
  - apps/ios/BuyLedger/Core/Domain/CurrencyCode.swift
  - apps/ios/BuyLedgerTests/AppConfigurationTests.swift
  - apps/ios/BuyLedgerTests/ContrastComplianceTests.swift
  - apps/ios/BuyLedgerUITests/Support/MenuInteraction.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersMergeFlowOperations.swift
  - apps/ios/BuyLedgerTests/OllamaClientTests.swift
  - shared/data-model/fixtures/expected/typescript/SampleProfile.ts
  - apps/ios/BuyLedger/Core/Dependencies/CampaignRepository.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignEditFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderFilterSheet.swift
  - apps/ios/BuyLedger/Resources/GoogleService-Info.example.plist
  - apps/ios/BuyLedger/App/Testing/BLUITestSeedData.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderRepository.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderFormatters.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersFeature+StateQuery.swift
  - apps/ios/BuyLedgerUITests/Screens/CampaignEditScreen.swift
  - CLAUDE.md
  - apps/ios/BuyLedger/Core/Dependencies/OrderSourceRepository.swift
  - apps/ios/BuyLedger/Core/Persistence/CampaignReminderRecord.swift
  - apps/ios/BuyLedgerTests/BiometricAuthClientTests.swift
  - apps/ios/BuyLedger/Features/AISummary/OllamaClient.swift
  - apps/ios/BuyLedgerTests/SettingsFeatureTests.swift
  - apps/ios/BuyLedger/Core/Networking/ExchangeRateClient.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/PaymentReceiptStatus.generated.swift
  - apps/ios/BuyLedger/Shared/Localization/AppLanguage.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/persistenceFailureViewBaseline.1.png
  - apps/ios/BuyLedgerUITests/Screens/InsightsScreen.swift
  - apps/ios/BuyLedger/Features/FX/FxView.swift
  - apps/ios/BuyLedgerTests/PaymentMethodPersistenceTests.swift
  - apps/ios/BuyLedgerTests/AppLockFeatureTests.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/LedgerOrderItem.generated.swift
  - shared/data-model/fixtures/expected/typescript/SampleStatus.ts
  - shared/data-model/README.md
  - apps/ios/BuyLedger/Core/Domain/Generated/LedgerCustomer.generated.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupNameEditorSheet.swift
  - apps/ios/BuyLedger/Features/Customers/CustomersFeature.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/States/BLLoadFailureView.swift
  - apps/ios/BuyLedger/Features/Orders/OrderDetailPath.swift
  - shared/data-model/fixtures/expected/typescript/SampleQuote.ts
  - apps/ios/BuyLedger/Core/Persistence/NameLookupPersistence.swift
  - shared/data-model/fixtures/expected/swift/SampleProfile.generated.swift
  - shared/data-model/schema/LedgerOrderItem.yaml
  - apps/ios/BuyLedgerTests/InsightsFeatureTests.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsStorage.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignDetailView.swift
  - apps/ios/BuyLedger/Features/Settings/AISummaryModelCatalog.swift
  - apps/ios/CLAUDE.md
  - apps/ios/BuyLedger/Core/Persistence/CampaignReminderPersistence.swift
  - apps/ios/BuyLedgerTests/NumericInputGroupingScanTests.swift
  - apps/ios/BuyLedger/Core/Domain/Campaign.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Tags/BLTagPill.swift
  - apps/ios/BuyLedger.xcodeproj/project.pbxproj
  - apps/ios/BuyLedgerUITests-Performance.xctestplan
  - apps/ios/BuyLedgerUITests/Tests/Tools/FxTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrderEditView.swift
  - apps/ios/BuyLedgerTests/ProjectionWriteBoundaryTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersFilterOperations.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/CampaignStatus.generated.swift
  - apps/ios/BuyLedgerTests/APIErrorMappingTests.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderRowView.swift
  - apps/ios/BuyLedger/Core/Persistence/ReconciliationStatusRecord.swift
  - apps/ios/BuyLedger/Features/App/RootTab.swift
  - apps/ios/BuyLedger/Features/Orders/Components/PaymentMethodEditorSheet.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Images/BLPhotoThumbnail.swift
  - apps/ios/BuyLedger/Core/Persistence/CurrencyMetadataRecord.swift
  - apps/ios/BuyLedgerUITests/Screens/FxScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Screen.swift
  - README.md
  - apps/ios/BuyLedger/Core/Persistence/OrderRecord.swift
  - apps/ios/BuyLedgerTests/ColorContrastTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLHeatmapDepth.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/Money.generated.swift
  - apps/ios/BuyLedgerUITests/Screens/OrderEditScreen.swift
  - apps/ios/BuyLedgerTests/PersistenceFailureFeatureTests.swift
  - apps/ios/BuyLedger/Core/Domain/OrderSummary.swift
  - apps/ios/BuyLedger/Features/AISummary/AISummaryView.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersView.swift
  - apps/ios/BuyLedger/Features/FX/ExchangeRateDTO.swift
  - apps/ios/BuyLedger/App/AppLaunchConfigurator.swift
  - apps/ios/BuyLedger/Features/Quote/QuoteFeature.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderDetailTests.swift
  - shared/data-model/schema/OrderStatus.yaml
  - apps/ios/BuyLedger/Core/Domain/FxRates.swift
  - apps/ios/BuyLedgerUITests/Support/Waiting.swift
  - apps/ios/BuyLedger/Core/Networking/HTTPClient.swift
  - apps/ios/BuyLedgerUITests/Support/AlertInteraction.swift
  - shared/data-model/fixtures/schema/sample-orders.yaml
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLMetrics.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/AISummaryTests.swift
  - shared/data-model/fixtures/schema/sample-enums.yaml
  - apps/ios/BuyLedger/Features/App/SidebarBadgeCounts.swift
  - apps/ios/BuyLedgerTests/NameLookupPersistenceTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/BiometricAuthClient.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/PaymentMethodInfo.generated.swift
  - apps/ios/BuyLedger/Core/Dependencies/PaymentMethodRepository.swift
  - apps/ios/BuyLedgerUITests/Support/Assertions.swift
  - shared/data-model/schema/LedgerOrder.yaml
  - apps/ios/BuyLedger/Features/Dashboard/DashboardFeature.swift
  - apps/ios/BuyLedgerTests/CampaignPersistenceTests.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderSelectableRow.swift
  - apps/ios/BuyLedgerUITests/Support/LaunchOptions.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLBarChartValue.swift
  - apps/ios/BuyLedgerTests/BLFormattersTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLBarChart.swift
  - apps/ios/BuyLedger/Resources/Localizable.xcstrings
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignDetailTests.swift
  - apps/ios/BuyLedger/Features/More/MoreView.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Progress/BLProgressBar.swift
  - apps/ios/BuyLedgerTests/PersistenceErrorContractTests.swift
  - shared/data-model/fixtures/expected/kotlin/SampleProfile.kt
  - apps/ios/BuyLedger/Core/Domain/Generated/FxRateSnapshot.generated.swift
  - apps/ios/BuyLedger/Core/Persistence/PaymentMethodPersistence.swift
  - apps/ios/BuyLedgerUITests/Screens/MergeFlowScreen.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Cards/BLCard.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderStatus+Presentation.swift
  - apps/ios/BuyLedger/Features/Insights/InsightsStats.swift
  - apps/ios/BuyLedger/Shared/Media/PhotoDataProcessor.swift
  - apps/ios/BuyLedger/Core/Persistence/OrderSourceRecord.swift
  - apps/ios/BuyLedgerTests/PhotoDataProcessorTests.swift
  - apps/ios/BuyLedgerTests/OrdersFeaturePerformanceTests.swift
  - apps/ios/BuyLedger/Features/App/RootSidebarLayout.swift
  - apps/ios/BuyLedger/Core/Persistence/OrderSourcePersistence.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Avatar/BLAvatar.swift
  - apps/ios/BuyLedgerTests/RootFeatureTests.swift
  - shared/data-model/fixtures/schema/sample-trait-matrix.yaml
  - apps/ios/BuyLedger/Features/App/PersistenceFailureView.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestHarness.swift
  - apps/ios/BuyLedger/Features/Quote/QuoteView.swift
  - apps/ios/BuyLedger/Features/App/AppScenePhaseCoordinator.swift
  - shared/data-model/schema/PaymentMethodInfo.yaml
  - apps/ios/BuyLedger/Core/Domain/Generated/CustomerTier.generated.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/ViewModifiers/BLHeroCardBackground.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignCrudTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewLongContentBaseline.1.png
  - apps/ios/BuyLedger/Core/Testing/BLUITestSeedProfile.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestDependencyOverrides.swift
  - apps/ios/BuyLedgerUITests/Screens/CampaignDetailScreen.swift
  - apps/ios/BuyLedger/Features/Insights/InsightsFeature.swift
  - apps/ios/BuyLedgerTests/DesignSystemSourceScanTests.swift
  - apps/ios/BuyLedger/Core/Sync/SyncMeta.swift
  - apps/ios/BuyLedgerUITests/Screens/OptionPickerScreen.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLPalette.swift
  - apps/ios/BuyLedgerTests/PrivacyManifestTests.swift
  - apps/ios/BuyLedger/Core/Persistence/CampaignRecord.swift
  - apps/ios/BuyLedger/Features/App/PersistenceFailureFeature.swift
  - apps/ios/BuyLedgerTests/HTTPClientTests.swift
  - shared/data-model/fixtures/expected/swift/SampleQuote.generated.swift
  - apps/ios/BuyLedger/Features/Orders/Components/MergePhotoPickerSheet.swift
  - apps/ios/BuyLedgerUITests/Screens/OrdersScreen.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewBaseline.1.png
  - apps/ios/BuyLedger/Features/Orders/LedgerOrder+OrderMutation.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrderItem.swift
  - shared/data-model/generator/src/datamodel-gen.ts
  - shared/data-model/schema/FxRateSnapshot.yaml
  - apps/ios/BuyLedgerTests/OrderEditFocusTests.swift
  - apps/ios/BuyLedger/Features/Dashboard/DashboardView.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupKind.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/AppLockTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Chips/BLFilterChip.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersBatchOperations.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLFormatters.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrder+Samples.swift
  - apps/ios/BuyLedger/Core/Networking/URLRequestBuilder.swift
  - apps/ios/BuyLedgerTests/CurrencyMetadataCacheTests.swift
  - apps/ios/BuyLedgerUITests/Support/AppNavigator.swift
  - apps/ios/BuyLedgerTests/OrderEditFeatureTests.swift
  - apps/ios/BuyLedger/Features/Customers/CustomersView.swift
  - apps/ios/BuyLedgerUITests/PhotoViewerPagingTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteViewBaseline.1.png
  - apps/ios/BuyLedgerUITests/Tests/Customers/CustomersTests.swift
  - apps/ios/BuyLedger/Core/Persistence/CampaignPersistence.swift
  - apps/ios/BuyLedger/Features/Orders/OrderStatusFilter.swift
  - apps/ios/BuyLedger/Core/Persistence/ReconciliationStatusPersistence.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderCreateTests.swift
  - apps/ios/BuyLedgerTests/OrderPersistenceTests.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/LaunchSmokeTests.swift
  - shared/data-model/fixtures/expected/kotlin/SampleReceipt.kt
  - apps/ios/BuyLedger/Features/AISummary/OllamaDTO.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignSummary.swift
  - apps/ios/BuyLedgerTests/OrderMergeFeatureTests.swift
  - apps/ios/BuyLedgerTests/OrdersFeatureTests.swift
  - shared/data-model/fixtures/expected/typescript/SampleReceipt.ts
  - apps/ios/BuyLedgerTests/CampaignReminderFailureTests.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderDetailView.swift
  - apps/ios/BuyLedger/Core/Dependencies/OpenSettingsClient.swift
  - shared/data-model/schema/Campaign.yaml
  - apps/ios/BuyLedger/Core/Dependencies/TelemetryClient.swift
  - apps/ios/BuyLedger/Core/Persistence/PersistenceError.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignListView.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersRegularViewMultiSelectBaseline.1.png
  - apps/ios/BuyLedgerUITests/Support/TextInput.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsView.swift
  - apps/ios/BuyLedgerTests/LocalizationCatalogTests.swift
  - apps/ios/BuyLedger/Features/FX/FxRates.swift
  - apps/ios/BuyLedgerTests/FxFeatureTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLDonutSegment.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupManagementView.swift
  - apps/ios/BuyLedgerTests/AppScenePhaseCoordinatorTests.swift
  - apps/ios/BuyLedger/Features/App/AppLockFeature.swift
  - apps/ios/BuyLedgerUITests/KeyboardDismissTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/CurrencyMetadataRepository.swift
  - apps/ios/BuyLedger/Core/Persistence/NameLookupRecord.swift
  - shared/data-model/fixtures/expected/kotlin/SampleStatus.kt
  - apps/ios/BuyLedger/Core/Persistence/PersistenceStoreQuarantineClient.swift
  - apps/ios/BuyLedgerTests/CampaignEditFeatureTests.swift
  - apps/ios/BuyLedger/Core/Testing/BLUITestConfiguration.swift
  - apps/ios/BuyLedger/Features/Insights/InsightsDateRange.swift
  - apps/ios/BuyLedgerTests/CampaignIntegrationTests.swift
  - apps/ios/BuyLedgerUITests/Screens/CampaignsScreen.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupManagementDestination.swift
  - apps/ios/BuyLedger/Core/Diagnostics/CrashDiagnosticsClient.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignFormatters.swift
  - apps/ios/BuyLedger.xctestplan
  - apps/ios/BuyLedgerUITests/Screens/PhotoViewerScreen.swift
  - apps/ios/BuyLedgerTests/SnapshotTests.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OptionPickerSheet.swift
  - apps/ios/BuyLedgerUITests/Screens/CustomersScreen.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/QuoteTests.swift
  - apps/ios/BuyLedgerUITests/Support/Diagnostics.swift
  - apps/ios/BuyLedger/Resources/Info.plist
  - apps/ios/BuyLedgerUITests/Support/BLUITestCase.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestSeedProfile.swift
  - apps/ios/BuyLedgerUITests.xctestplan
  - shared/data-model/schema/CustomerTier.yaml
  - apps/ios/BuyLedger.xcodeproj/xcshareddata/xcschemes/BuyLedger.xcscheme
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Status/BLStatusPill.swift
  - apps/ios/BuyLedgerTests/InsightsAttributionTests.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/LedgerOrder.generated.swift
  - apps/ios/BuyLedgerTests/LookupCatalogTests.swift
  - apps/ios/BuyLedgerTests/QuoteFeatureTests.swift
  - apps/ios/BuyLedgerUITests/Screens/AISummaryScreen.swift
  - shared/data-model/fixtures/expected/swift/SampleGrade.generated.swift
  - shared/data-model/fixtures/expected/swift/SampleSequence.generated.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignEditView.swift
  - apps/ios/BuyLedgerUITests/Screens/DashboardScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/OrderDetailScreen.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderMergeCandidateSheet.swift
  - apps/ios/BuyLedger/Core/Persistence/OrderPersistence.swift
  - apps/ios/BuyLedger/Resources/InfoPlist.xcstrings
  - apps/ios/BuyLedgerTests/OrdersFilterOperationsTests.swift
  - apps/ios/BuyLedger/Core/Networking/HTTPMethod.swift
  - apps/ios/BuyLedgerUITests/Screens/AppLockScreen.swift
  - shared/data-model/fixtures/expected/typescript/SampleSequence.ts
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Forms/PaymentMethodEditorSheet.swift
  - apps/ios/BuyLedger/Shared/Extensions/Image+Extensions.swift
  - shared/data-model/fixtures/expected/swift/SampleStatus.generated.swift
  - apps/ios/README.md
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Buttons/BLButtonStyle.swift
  - shared/data-model/fixtures/expected/kotlin/SampleQuote.kt
  - apps/ios/BuyLedgerTests/OrderCalculationTests.swift
  - shared/data-model/fixtures/expected/typescript/SamplePreference.ts
  - apps/ios/BuyLedger/Core/Testing/BLUITestHarness.swift
  - apps/ios/BuyLedgerTests/OrdersSearchCancellationTests.swift
  - apps/ios/BuyLedger/Core/Domain/Campaign+Samples.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/ViewModifiers/BLCardShadow.swift
  - apps/ios/BuyLedger/Features/AISummary/AISummaryFeature.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLTone.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignListTests.swift
  - apps/ios/BuyLedger.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved
  - apps/ios/BuyLedger/Core/Persistence/PersistenceStoreQuarantine.swift
  - apps/ios/BuyLedgerTests/CalendarReminderTests.swift
  - .github/workflows/ci.yml
  - apps/ios/BuyLedger/Features/Lookups/LookupManagementFeature.swift
  - apps/ios/BuyLedgerTests/DashboardFeatureTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrderEditFeature.swift
  - shared/data-model/fixtures/expected/kotlin/SampleGrade.kt
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewBaseline.1.png
  - apps/ios/BuyLedger/Core/Persistence/PersistenceContainer.swift
  - apps/ios/BuyLedgerTests/ExchangeRateClientTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/dashboardViewBaseline.1.png
  - apps/ios/BuyLedger/Core/Dependencies/CategoryRepository.swift
  - apps/ios/BuyLedgerTests/ColorContrast.swift
  - apps/ios/BuyLedgerTests/BLUITestConfigurationTests.swift
  - apps/ios/BuyLedger/Features/Dashboard/DashboardStats.swift
  - apps/ios/BuyLedgerTests/OrderStatusTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteViewRateUnavailable.1.png
  - apps/ios/BuyLedger/App/AppDelegate.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewLongIdentifierBaseline.1.png
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewMultiSelectBaseline.1.png
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrdersListTests.swift
  - apps/ios/BuyLedger/Core/Persistence/CategoryPersistence.swift
  - apps/ios/BuyLedger/Core/Testing/BLUITestSeedData.swift
  - apps/ios/BuyLedgerTests/InsightsStatsTests.swift
  - apps/ios/BuyLedgerTests/BLPhotoViewerTests.swift
  - apps/ios/BuyLedgerTests/CampaignSummaryTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Pickers/OptionPickerSheet.swift
  - apps/ios/BuyLedgerUITests/Tests/Performance/LaunchPerformanceTests.swift
  - shared/data-model/fixtures/expected/kotlin/SamplePreference.kt
  - apps/ios/BuyLedgerTests/BLAccessibilityIDTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/CalendarReminderClient.swift
  - apps/ios/BuyLedger/Core/Domain/OrderStatus.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrdersToolbarContent.swift
  - apps/ios/BuyLedger/Core/Persistence/BuyLedgerSchema.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/HarnessSelfCheckTests.swift
  - apps/ios/BuyLedger/Core/Persistence/CurrencyMetadataPersistence.swift
  - apps/ios/BuyLedgerTests/PersistenceRecoveryTests.swift
  - apps/ios/BuyLedger/Features/Settings/AppLanguage.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/States/BLDelayedProgressView.swift
  - apps/ios/BuyLedgerUITests/Screens/QuoteScreen.swift
  - shared/data-model/schema/PaymentReceiptStatus.yaml
  - apps/ios/BuyLedgerTests/TestDependencies.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersFeature.swift
  - apps/ios/BuyLedgerUITests/Support/ValueParsing.swift
  - apps/ios/BuyLedgerTests/AccessibilityConventionScanTests.swift
  - apps/ios/BuyLedger/Core/Domain/OrderMerge.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLDonutChart.swift
  - shared/data-model/fixtures/expected/swift/SamplePreference.generated.swift
  - apps/ios/BuyLedger/Core/Dependencies/NameLookupOperations.swift
  - apps/ios/BuyLedger/Features/Orders/OrderDraft.swift
  - shared/data-model/schema/CampaignStatus.yaml
  - apps/ios/BuyLedger/Features/Orders/OrdersCompactView.swift
  - apps/ios/BuyLedger/Features/Orders/OrderDatePeriod.swift
  - apps/ios/BuyLedgerTests/OrdersLoadStateTests.swift
  - apps/ios/BuyLedgerUITests/Screens/SettingsScreen.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderMergeTests.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupCatalog.swift
  - apps/ios/BuyLedger/Features/App/AppLockView.swift
  - apps/ios/BuyLedger/Core/Networking/ExchangeRateDTO.swift
  - apps/ios/BuyLedgerTests/AISummaryFeatureTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/CampaignReminderRepository.swift
  - apps/ios/BuyLedger/Features/Customers/CustomerRankBadgeStyle.swift
  - apps/ios/BuyLedger/Core/Sync/SyncQueueItem.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderEditDirtyTests.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsFeature.swift
  - apps/ios/BuyLedgerTests/CustomersFeatureTests.swift
  - apps/ios/BuyLedgerTests/OrderDraftTests.swift
  - apps/ios/BuyLedgerTests/TestSuiteIntegrityTests.swift
  - apps/ios/BuyLedger/Features/FX/FxFeature.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestConfiguration.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests.swift
  - apps/ios/BuyLedger/Core/Persistence/CategoryRecord.swift
  - shared/data-model/fixtures/expected/typescript/SampleGrade.ts
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLStatusHue.swift
  - apps/ios/BuyLedger/Features/FX/ExchangeRateClient.swift
  - apps/ios/BuyLedger/Features/Orders/OrderMergeFeature.swift
  - apps/ios/BuyLedger/Shared/Extensions/Decimal+Extensions.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/OrderStatus.generated.swift
  - apps/ios/BuyLedgerUITests/Support/SheetInteraction.swift
  - apps/ios/BuyLedgerAccessibilityIDs/BLAccessibilityID.swift
  - apps/ios/BuyLedgerUITests/Tests/Insights/InsightsTests.swift
  - apps/ios/BuyLedgerTests/OrderMergeTests.swift
  - apps/ios/BuyLedger/Features/Insights/InsightsView.swift
tests:
  - shared/data-model/generator/test/datamodel-gen.test.ts
-->

---
### Requirement: The product contains no provider credential

The built product SHALL NOT contain a key of the exchange rate provider or of an AI provider, in its executable, its information property list or any bundled file, and the build settings SHALL NOT define one. The only backend setting in the product SHALL be the host name of the backend. The upload script SHALL refuse to package a build while the local configuration still defines a provider key, and SHALL inspect the archive before it uploads: an information property list entry with the name of a former provider key, or text that has the prefix of an Anthropic credential, SHALL stop the upload.

#### Scenario: Inspecting a release archive

- **WHEN** the application bundle and the packaging log of a release are searched for the provider keys
- **THEN** neither key is found

#### Scenario: The local configuration still contains an old key

- **GIVEN** the configuration file of the developer still defines `ANTHROPIC_API_KEY`
- **WHEN** the upload script runs
- **THEN** it exits with a failure that names the setting without printing its value, and no archive is created

---
### Requirement: An issued provider credential stays in the memory of the app

The app SHALL request the credential of the AI provider from the backend with a key pair that it generates for that request, and SHALL keep the private key and the opened credential only in the memory of the process. The app SHALL NOT write an issued credential to the secure credential storage of the platform, preferences, the ledger database or any other file, because it ends within an hour and a stored copy would only add a place from which it can be read. The credential SHALL NOT appear in logs, or in the state or outputs of a shared store.

#### Scenario: The app is relaunched

- **GIVEN** the app received a credential ten minutes ago
- **WHEN** the app is terminated and launched again, and the user opens the AI summary
- **THEN** the app requests a credential from the backend

#### Scenario: Searching the device for the credential

- **WHEN** the app has received a credential and produced a summary
- **THEN** no Keychain item, no user default and no file in the app container contains the credential

#### Scenario: Opening the shared sample

- **WHEN** the iOS tests load the private key of the sealed sample in `shared/backend-contract/` with the library that the app uses
- **THEN** the public key that they derive, written as the app writes it into a request, equals the public key in that file, and opening the sealed content yields the plaintext stated in the file

---
### Requirement: An issued provider credential is used only until it ends

The app SHALL request a credential only when the user asks for a summary and no usable credential is in memory. It SHALL keep the credential together with its type and the moment at which it ends: `expiresAfter` seconds after the moment at which it sent the request. A credential in memory SHALL be usable while at least 60 seconds remain, and SHALL NOT be usable when the moment of the request lies in the future, because the clock of the device was changed. A credential that has just been received SHALL be used for the summary that waits for it.

When no usable credential is in memory and none can be obtained within 20 seconds, the sheet SHALL show the failure. A credential that arrives after those 20 seconds SHALL be kept for the next summary.

The app SHALL send a credential with the type `access_token` as a bearer token in the `Authorization` header, and a credential with the type `api_key` in the API key header of the provider. When the backend answers with any other type, the app SHALL treat the AI summary as no longer offered to this version of the app and SHALL NOT keep the credential. The tests of the app SHALL read the three credential samples of `shared/backend-contract/` and their `future/` versions.

Requests for a credential that overlap SHALL share one request to the backend. That request and the keeping of its result SHALL NOT depend on the screen that started them: closing one summary SHALL end only its own waiting.

When the AI provider rejects an issued credential as invalid, the app SHALL discard it and SHALL request a credential once. When the new credential differs from the rejected one, the app SHALL keep it and SHALL repeat the summary request once with it. When the backend returns the rejected credential again, the app SHALL NOT keep it and SHALL show the authentication failure. When the AI provider rejects the new credential as well, the app SHALL discard it, SHALL NOT request another one for that summary, and SHALL show the authentication failure.

A permission failure SHALL NOT start another request, because it states that the credential is genuine and lacks a right, and the backend would issue a credential of the same workspace. The app SHALL then keep the credential and SHALL show the authentication failure.

#### Scenario: The backend cannot be reached and a usable credential is in memory

- **GIVEN** the credential in memory lasts another ten minutes, and the stored menu of the models is less than 24 hours old
- **WHEN** the user opens the AI summary and the backend cannot be reached
- **THEN** the summary is requested at once with the credential in memory

#### Scenario: The provider ended the credential early

- **GIVEN** the AI provider no longer accepts the credential in memory, and the backend issues a new one
- **WHEN** the user opens the AI summary
- **THEN** the summary is produced with the new credential and the user sees no failure

#### Scenario: The backend still issues the rejected credential

- **GIVEN** the AI provider rejects the credential in memory and the backend still issues the same one
- **WHEN** the user opens the AI summary
- **THEN** the sheet shows the authentication failure after one summary request and one credential request, and the next summary requests a credential again

#### Scenario: The provider rejects the new credential as well

- **GIVEN** the AI provider rejects the credential in memory, the backend issues a different one, and the AI provider rejects that one too
- **WHEN** the user opens the AI summary
- **THEN** the sheet shows the authentication failure after two summary requests and one credential request, and the next summary requests a credential again

#### Scenario: The backend issues an API key

- **WHEN** the app reads the sample of a response whose `credentialType` is `api_key`
- **THEN** the next summary request carries the credential in the API key header of the provider and no `Authorization` header

#### Scenario: The backend issues a type that the app does not know

- **WHEN** the backend answers with a `credentialType` that the app does not know
- **THEN** the sheet states that the summary is not available, offers no retry, and the app keeps no credential

#### Scenario: Two summaries start at the same time

- **WHEN** two summary requests need a credential at the same moment and none is in memory
- **THEN** the backend receives one credential request and both summaries use its result

#### Scenario: One of two windows is closed

- **GIVEN** two windows on an iPad each opened an AI summary, no credential is in memory, and both wait for the same credential request
- **WHEN** the user closes the summary in the window that started the request
- **THEN** the request completes, its credential is kept, and the summary of the other window uses it

#### Scenario: The AI provider denies permission

- **WHEN** the AI provider answers a summary request with a permission failure
- **THEN** the sheet shows the authentication failure after one summary request, the backend receives no credential request, and the credential in memory is unchanged

##### Example: which credential a summary uses

| Credential in memory | Backend answer | Credential used | In memory afterwards |
| -------------------- | -------------- | --------------- | -------------------- |
| none | new credential | new credential | new credential |
| none | failure | none, the sheet shows the failure | none |
| 60 seconds remain | not asked | the one in memory | unchanged |
| 59 seconds remain | new credential | new credential | new credential |
| 59 seconds remain | failure | none, the sheet shows the failure | none |
| none | new credential after 25 seconds | none, the sheet shows a connection problem | new credential |
| requested at a moment in the future | new credential | new credential | new credential |

---
### Requirement: Issuing a provider credential is an accepted risk with its precondition

A credential that the backend issues to a genuine app instance can be extracted by the person who controls the device, and works until it ends. The documentation SHALL record this as an evaluated and accepted risk, SHALL name the precondition under which the acceptance holds, and SHALL state what replaces the issued credential when that precondition cannot be met any more.

The precondition is that the conditions of "The backend issues credentials only while the workspace of the AI provider is limited" in `backend-deployment` hold. The documentation SHALL refer to that requirement and SHALL NOT list its conditions again, so that they cannot drift apart. It SHALL NOT claim that an extracted credential works only with the models of the menu: the AI provider limits groups of models, and the spending limit is what bounds the loss.

When one of the conditions stops holding, the developer SHALL pause the issuing until it holds again, as that requirement states. When it cannot be restored, the AI requests SHALL go through the backend, and the app SHALL NOT receive a credential of the AI provider any more.

#### Scenario: The acceptance and its precondition are discoverable

- **WHEN** a reader examines how the credential of the AI provider reaches the app
- **THEN** the documentation states that a credential on a device can be extracted and when it ends, names the requirement of `backend-deployment` that contains the precondition, and states what replaces the issued credential

#### Scenario: Issuing is paused

- **GIVEN** the developer paused the issuing of the production environment
- **WHEN** the last issued credential has ended and the user opens the AI summary
- **THEN** the sheet shows the failure of the backend and offers retry, and the rest of the app keeps working

---
### Requirement: A user-supplied AI summary key takes precedence over the issued credential

The app SHALL let the user save their own API key for the AI summary provider and clear it again. A saved key SHALL be stored only in the platform's secure credential storage, under the identifier that the AI summary provider catalog gives for that provider. It SHALL leave the device only through that storage's own sync, backup or restore mechanisms, where any copy kept in the cloud SHALL be end-to-end encrypted, and through the summary requests to that provider, and SHALL NOT be sent to the BuyLedger backend. Its value SHALL NOT appear in preferences, the ledger database, other app files, logs, or the state or outputs of a shared store. A key being typed SHALL stay in the platform's view state until the user saves it; saving SHALL send it to the settings store once, inside the save intent and wrapped in a type that prints a masked value, and the store SHALL NOT keep it after handling that intent.

While a saved key exists, AI summary requests SHALL use it, SHALL send it in the API key header of the provider, and SHALL NOT request a credential from the backend; after the user clears it, AI summary requests SHALL use the issued credential again. A saved key SHALL be used even when the backend no longer issues credentials to this version of the app or its model menu no longer contains the provider. When the AI provider reports the saved key as invalid or denies it permission, the sheet SHALL show the authentication failure together with a statement that the user's own key was rejected and where to replace or clear it, the saved key SHALL stay stored, and the app SHALL NOT repeat the request with an issued credential.

Reading, saving and clearing the saved key SHALL report failures as results. When the saved key cannot be read, the app SHALL log the failure category without the key and SHALL use the issued credential. A failed save or clear SHALL be shown to the user and SHALL leave the previous key in effect. The app SHALL NOT display the value of any key; the settings page SHALL show only whether the AI summary uses the user's own key or the access that BuyLedger provides, and SHALL NOT contact the backend to find out. Only the AI summary SHALL accept a user-supplied key.

#### Scenario: A saved key is used for the summary

- **GIVEN** the backend can issue a credential
- **WHEN** the user saves their own key and requests an AI summary
- **THEN** the summary request carries the user's key in the API key header of the provider and no `Authorization` header, and the backend receives no credential request

#### Scenario: Clearing the saved key returns to the issued credential

- **WHEN** the user clears their saved key and requests an AI summary
- **THEN** the summary request carries the credential that the backend issued

#### Scenario: The provider rejects the user's key

- **GIVEN** the user saved a key that the AI provider reports as invalid
- **WHEN** the user opens the AI summary
- **THEN** the sheet shows the authentication failure and names the user's own key as the cause after one summary request, the backend receives no credential request, and the saved key is unchanged

#### Scenario: The provider denies permission to the user's key

- **GIVEN** the user saved a genuine key that lacks the permission for the selected model
- **WHEN** the user opens the AI summary
- **THEN** the sheet shows the authentication failure and names the user's own key as the cause after one summary request, and the backend receives no credential request

#### Scenario: The backend cannot be reached and a key is saved

- **GIVEN** the user saved their own key and the stored model menu is older than 24 hours
- **WHEN** the user opens the AI summary and the backend does not answer
- **THEN** the summary is requested with the user's key at most five seconds later

#### Scenario: The backend no longer serves this app version and a key is saved

- **GIVEN** the user saved their own key and never chose a model
- **WHEN** the user opens the AI summary and the menu of the backend contains only the provider `example-provider`
- **THEN** the summary is requested from the AI provider with the user's key and the built-in default model of the app

#### Scenario: The saved key cannot be read

- **GIVEN** the user saved their own key
- **WHEN** the user opens the AI summary and the secure credential storage reports a failure while reading it
- **THEN** the summary request carries the issued credential, and the failure category is logged without a key

#### Scenario: The saved value is never shown

- **WHEN** the user returns to the settings screen after saving a key
- **THEN** the AI summary section states that the user's own key is in use, and the key entry field is empty

#### Scenario: A failed save keeps the entry

- **GIVEN** the secure credential storage reports a failure when saving
- **WHEN** the user saves a key
- **THEN** the entry sheet stays open with the typed key, an error is shown, and the AI summary section still states the previous key source

#### Scenario: The key stays out of shared state

- **WHEN** the user saves a key and the settings store's tests record its states and outputs and print the save intent
- **THEN** no recorded state or output contains the key value, and the printed save intent shows the masked value

#### Scenario: The saved key syncs through iCloud Keychain on iOS

- **WHEN** the user saves a key on iOS
- **THEN** the key is a Keychain item marked synchronizable with accessibility `kSecAttrAccessibleAfterFirstUnlock`, and neither UserDefaults nor any file in the app container contains the key value

#### Scenario: Clearing on iOS removes the synced key

- **GIVEN** the user saved their own key
- **WHEN** the user confirms clearing their key on iOS
- **THEN** the synchronizable Keychain item is deleted, and the confirmation states beforehand that the key is removed from every device that syncs the user's iCloud Keychain

#### Scenario: Blank input is not saved

- **WHEN** the user enters only whitespace in the key entry field
- **THEN** the save action is unavailable and no key is stored

---
### Requirement: A release is submitted for review only while the precondition for issued credentials holds

Before a release is submitted for review in a public store, the developer SHALL confirm that the precondition of "Issuing a provider credential is an accepted risk with its precondition" holds for the production backend. The confirmation SHALL cover every condition that the precondition refers to, and SHALL be made from the current settings at the AI provider instead of the record of an earlier confirmation. When one condition does not hold, the release SHALL NOT be submitted for review.

#### Scenario: The spending limit is missing before submission

- **GIVEN** the provider workspace of the production backend has no monthly spending limit
- **WHEN** the developer prepares to submit a release for review
- **THEN** the release is not submitted until the limit and the notification are configured

#### Scenario: A model group outside the menu became usable

- **GIVEN** the provider workspace of the production backend has a monthly spending limit and a spending notification, and the rate limit of a model group without a model of the menu is above zero
- **WHEN** the developer prepares to submit a release for review
- **THEN** the release is not submitted until that rate limit is zero
