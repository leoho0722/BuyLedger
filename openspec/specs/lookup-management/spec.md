# lookup-management Specification

## Purpose

TBD - created by archiving change 'lookup-management-macos-card-style'. Update Purpose after archive.

## Requirements

### Requirement: Platform-adaptive lookup management presentation

The lookup management screens (for order source, category, payment method, reconciliation status and fee item) SHALL render a system List on iOS and iPadOS. The presentation MUST NOT change the available operations or the underlying data.

#### Scenario: iOS and iPadOS keep the system List

- **WHEN** a lookup management screen is shown on iOS or iPadOS
- **THEN** the screen presents the system List with a section header, trailing swipe actions for delete and for rename or edit, and the existing footer


<!-- @trace
source: 02-fee-items-and-lookups
updated: 2026-11-20
code:
  - apps/ios/BuyLedger/App/Testing/BLUITestHarness.swift
  - apps/ios/BuyLedger/App/Testing/Configuration/BLUITestConfiguration.swift
  - apps/ios/BuyLedger/App/Testing/Overrides/DependencyValues+BLUITestLookupOverrides.swift
  - apps/ios/BuyLedger/App/Testing/Overrides/DependencyValues+BLUITestOverrides.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestCategoryFilterSeed.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestLargeCategoryFilterSeed.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedAnalytics.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedCampaigns.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedCategoryFilter.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+Analytics.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+Builders.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+Campaigns.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+CategoryFilter.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+CategoryFilterLarge.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+Fees.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+Orders.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedLargeCategoryFilter.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedOrderBuilder.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedOrderValues.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedOrders.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedProfile.swift
  - apps/ios/BuyLedger/Core/Domain/AcceptedPaymentMethod.swift
  - apps/ios/BuyLedger/Core/Domain/FeeBaseAmounts.swift
  - apps/ios/BuyLedger/Core/Domain/FeeCalculation.swift
  - apps/ios/BuyLedger/Core/Domain/FeeEntryOrigin.swift
  - apps/ios/BuyLedger/Core/Domain/FeeItemInfo.swift
  - apps/ios/BuyLedger/Core/Domain/FeeItemValue.swift
  - apps/ios/BuyLedger/Core/Domain/FeeRateBase.swift
  - apps/ios/BuyLedger/Core/Domain/FeeRounding.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrder.swift
  - apps/ios/BuyLedger/Core/Domain/LookupNameOrdering.swift
  - apps/ios/BuyLedger/Core/Domain/OrderFeeEntry.swift
  - apps/ios/BuyLedger/Core/Domain/OrderFeeEntryCombination.swift
  - apps/ios/BuyLedger/Core/Domain/OrderFeeEntryResolution.swift
  - apps/ios/BuyLedger/Core/Domain/OrderFeeEntryResolver.swift
  - apps/ios/BuyLedger/Core/Domain/OrderMerge.swift
  - apps/ios/BuyLedger/Core/Domain/OrderSourceInfo.swift
  - apps/ios/BuyLedger/Core/Extensions/Decimal+Extensions.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/BuyLedgerDatabase.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/BuyLedgerSchema.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/FeeBackfill.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/FeeBackfillMigration.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/FeeBackfillRecords.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/PersistenceContainer.swift
  - apps/ios/BuyLedger/Core/Persistence/Records/FeeItemRecord.swift
  - apps/ios/BuyLedger/Core/Persistence/Records/OrderRecord.swift
  - apps/ios/BuyLedger/Core/Persistence/Records/OrderSourceRecord.swift
  - apps/ios/BuyLedger/Core/Persistence/Records/PersistedAcceptedPaymentMethod.swift
  - apps/ios/BuyLedger/Core/Persistence/Records/PersistedFeeEntry.swift
  - apps/ios/BuyLedger/Core/Persistence/Records/PersistedFeeItemValue.swift
  - apps/ios/BuyLedger/Features/App/Presentation/Root/RootFeature.swift
  - apps/ios/BuyLedger/Features/Campaigns/Presentation/CampaignEdit/CampaignEditFeature.swift
  - apps/ios/BuyLedger/Features/Campaigns/Presentation/CampaignEdit/CampaignEditView.swift
  - apps/ios/BuyLedger/Features/Campaigns/Presentation/CampaignPresentation/CampaignPresentationFeature.swift
  - apps/ios/BuyLedger/Features/Campaigns/Presentation/CampaignPresentation/CampaignPresentationQueue.swift
  - apps/ios/BuyLedger/Features/Campaigns/Presentation/Root/CampaignView.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/FeeItemRecords.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/LookupRecordDispatch.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/LookupService.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/NameLookupRecords.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/OrderSourceRecords.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/PaymentMethodRecords.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemCollisionPolicy.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemReferences.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemRejection.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemRules.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemViolation.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemWriteOutcome.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemWriteResult.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/LookupCatalog.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/LookupCatalogKind.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/LookupManagedKind.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceCollisionPolicy.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceConfigurationRules.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceConfigurationViolation.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceInfo+FeeItemReferenceRewriting.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceInfo+Merging.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceInfo+PaymentMethodReferenceRewriting.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceMerging.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceRejection.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceWriteOutcome.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/PaymentMethodReferences.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/SharedKey+LookupCatalog.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/FeeItemRejection+Message.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/FeeItemRejectionMessage.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupAlerts.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupItemList.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupItemOperations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupItemRowAction.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupNameEditorSheet.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupNotice.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupPresentationQueue.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupWriteFailure.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/OrderSourceConfigurationViolation+Message.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/OrderSourceRejection+Message.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemEditForm/FeeItemEditFormFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemEditForm/FeeItemEditFormSheet.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemEditForm/FeeItemEditSubmission.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemManagement/FeeItemManagementFeature+Destination.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemManagement/FeeItemManagementFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemManagement/FeeItemManagementPresentations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemManagement/FeeItemManagementView.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemManagement/FeeItemOperations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Formatting/FeeCalculation+Presentation.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Formatting/FeeRateBase+Presentation.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Formatting/FeeRounding+Presentation.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/LookupCatalog/LookupCatalogFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/AcceptedPaymentMethodDraft.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/AcceptedPaymentMethodRow.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/OrderSourceEditFormFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/OrderSourceEditFormSheet.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/OrderSourceEditProblem.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/OrderSourceEditSubmission.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/OrderSourceFeeDraft.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/OrderSourceFeeRow.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/PaymentFeeRow.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceManagement/OrderSourceManagementFeature+Destination.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceManagement/OrderSourceManagementFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceManagement/OrderSourceManagementPresentations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceManagement/OrderSourceManagementView.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodCorrection/PaymentMethodCorrectionFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodManagement/PaymentMethodManagementFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodManagement/PaymentMethodManagementPresentations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodManagement/PaymentMethodManagementView.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/LookupManagementFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/Views/LookupManagementPresentations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/Views/LookupManagementView.swift
  - apps/ios/BuyLedger/Features/More/Presentation/Root/MoreFeature.swift
  - apps/ios/BuyLedger/Features/More/Presentation/Root/MoreView.swift
  - apps/ios/BuyLedger/Features/Orders/Data/OrderService.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderCategoryPicker/OrderCategoryPickerFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderCategoryPicker/OrderCategoryPickerSheet.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/Models/OrderDraft+WriteResult.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/Operations/OrderEditOperations.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/OrderEditFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/Views/OrderEditView.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderFilter/OrderFilterFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderFilter/Views/OrderFilterSheet.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Operations/OrdersFilterOperations.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/OrderListFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Queries/OrdersListQuery.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Views/OrdersCompactListView.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderMerge/OrderMergeCandidateSheet.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderMerge/OrderMergeFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderWrites/OrderWritesFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderWrites/OrdersCascadeOperations.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderWrites/OrdersCascadeRequest.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrdersPresentation/OrdersPresentationFeature+Destination.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrdersPresentation/OrdersPresentationFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrdersPresentation/OrdersPresentationQueue.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/OrdersFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersContainerPlan+Presentation.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersContainerPlan+Requests.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersContainerPlan+Writes.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersEditorOptions.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersMergeFlowOperations.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersWriteOutcome.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Requests/OrdersRootRequest.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Views/OrdersCompactView.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Views/OrdersRegularListContent.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Views/OrdersView.swift
  - apps/ios/BuyLedger/Resources/Localizable.xcstrings
  - apps/ios/BuyLedgerAccessibilityIDs/BLAccessibilityID+More.swift
  - apps/ios/BuyLedgerAccessibilityIDs/BLAccessibilityID+Orders.swift
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestConfigurationInvalidValuesTests.swift
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestSeedCategoryFilterTests.swift
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestSeedDataCategoryFilterTests.swift
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestSeedDataTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/FeeBaseAmountsTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/LedgerOrderFeeBaseAmountsTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/LedgerOrderFeeItemRenamingTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/LedgerOrderMergeTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/LedgerOrderRebuildTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/LookupNameOrderingTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderFeeEntryAmountTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderFeeEntryCombinationTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderFeeEntryResolverTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderMergeTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderSourceInfoFeeItemReferencesTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderSourceInfoMergingTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderSourceInfoPaymentMethodReferencesTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillMigrationTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillRecordsTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillTestSupport.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/PersistedValueShapeTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/SchemaMigrationTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/SchemaShapeGuardTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureCampaignLoadingTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureCampaignsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureCascadeTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureDefaultCurrencyTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureFeeItemManagementTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureFeeItemOrdersTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureFeeItemTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLoadRequestsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogAdditionsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogRequestsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupRenameTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupSyncTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureNewOrderOptionsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeaturePaymentMethodCorrectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignEditFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignFeaturePresentationTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignFeatureReminderCancellationTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignIntegrationDeleteTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignIntegrationRenameTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignPresentationQueueTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/FeeItemEditFormFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/FeeItemManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/FeeItemReferencesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/FeeItemRejectionMessageTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/FeeItemRulesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupCatalogFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupCatalogTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeatureAlertTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeatureFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeatureFormsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceCatalogResultTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceFeeItemCascadeTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceFeeItemsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceOrderSourceCascadeTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceOrderSourceConfigurationTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServicePaymentMethodAtomicityTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServicePaymentMethodEditsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServicePaymentMethodSelectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceRenameNoOpsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceRenamesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceConfigurationRulesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceEditFormFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceInfoFeeItemReferencesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceInfoMergingTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceInfoPaymentMethodReferencesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureAlertTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureFormsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceMergingTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodCorrectionFeatureConfirmationTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureAlertTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureCorrectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureStoredOrdersTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodReferencesTests.swift
  - apps/ios/BuyLedgerTests/Features/More/MoreFeatureFeeItemRelayTests.swift
  - apps/ios/BuyLedgerTests/Features/More/MoreFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderCategoryPickerFeatureDismissalTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderCategoryPickerFeatureSelectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderCategoryPickerFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderCategoryPickerFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderDraftCustomerTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderDraftTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderEditCampaignOptionsTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderEditFeatureDiscardTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderEditFeaturePaymentMethodTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderEditFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderFilterFeatureClearTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderFilterFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderListFeatureCategoryPickerApplyTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderListFeatureFilterSheetTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderMergeFeatureCandidateSelectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderServiceDecodingTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderServiceFeeEntriesTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderServiceMergeFailureMappingTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderServiceMergeTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderServicePropertiesToFetchTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderWritesFeatureMergeTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderWritesFeatureRequestsTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderWritesFeatureStoredOrdersTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersCascadeOperationsStoredOrdersTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersContainerPlanPresentationTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersContainerPlanWritesTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureAISummaryProjectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureCreateTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureDeleteEditFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureEditFieldsTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureFailureTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureFormPrefillTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureMergeSaveTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureMergeTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureMergeWritesTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureOptionWriteFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureSaveFailureTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureStatusFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureStatusWritesTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFilterOperationsFilterSheetTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersPresentationFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersPresentationFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersPresentationFeatureTransitionTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersViewLayoutTests.swift
  - apps/ios/BuyLedgerTests/Fixtures/FeeItemInfo+Fixture.swift
  - apps/ios/BuyLedgerTests/Fixtures/LedgerOrder+Fixture.swift
  - apps/ios/BuyLedgerTests/Fixtures/OrderSourceInfo+Fixture.swift
  - apps/ios/BuyLedgerTests/Guards/ActionGrouping/ActionGroupingScanTests.swift
  - apps/ios/BuyLedgerTests/Guards/ActionGrouping/ActionGroupingScanner.swift
  - apps/ios/BuyLedgerTests/Guards/OrderListSnapshotSourceScanTests.swift
  - apps/ios/BuyLedgerTests/Guards/OrderServicePropertiesToFetchTests.swift
  - apps/ios/BuyLedgerTests/Guards/ProjectionWriteBoundary/ProjectionWriteBoundaryGuardsTests.swift
  - apps/ios/BuyLedgerTests/Guards/ServiceOwnership/ServiceOwnershipScanDatabaseCasesTests.swift
  - apps/ios/BuyLedgerTests/Guards/ServiceOwnership/ServiceOwnershipScanReferenceCasesTests.swift
  - apps/ios/BuyLedgerTests/Guards/ServiceOwnership/ServiceOwnershipScanTests.swift
  - apps/ios/BuyLedgerTests/Guards/ToolReadableWidthGuardTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotLookupsTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotLookupsTests/feeItemManagementEmptyBaseline.1.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMoreTests/moreView_預設清單_顯示各入口.1.png
  - apps/ios/BuyLedgerTests/Support/CampaignFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Support/Decimal+TestLiteral.swift
  - apps/ios/BuyLedgerTests/Support/OrderServiceResidueTestSupport.swift
  - apps/ios/BuyLedgerTests/Support/OrdersFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Support/ResidueProbeModels.swift
  - apps/ios/BuyLedgerTests/Support/RootFeatureTestSupport.swift
  - apps/ios/BuyLedgerUITests/Screens/App/RootNavigationScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Campaigns/CampaignsScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Customers/CustomersScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Dashboard/DashboardScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Insights/InsightsScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/More/FeeItemEditScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/More/LookupManagementScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/More/OrderSourceEditScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/More/SettingsScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Orders/OrderDetailScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Orders/OrdersScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Tools/FxScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Tools/QuoteScreen.swift
  - apps/ios/BuyLedgerUITests/Support/LaunchOptions.swift
  - apps/ios/BuyLedgerUITests/Support/MoreDestinationIdentifiers.swift
  - apps/ios/BuyLedgerUITests/Support/XCTestCase+PlatformScope.swift
  - apps/ios/BuyLedgerUITests/Support/XCUIApplication+PickerInteraction.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignDetailUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignEditDateRowUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignEditUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignsProgressAccessibilityUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignsUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Customers/CustomersLoadStateUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Customers/CustomersUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Customers/RootNavigationCustomerOrdersUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Dashboard/DashboardLayoutUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/CampaignEditInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/FxInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/LookupManagementInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/MergeFlowInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/OptionPickerInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/OrderEditInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/OrdersSearchInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/QuoteInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/SettingsInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Insights/InsightsLaunchLoadingUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Insights/InsightsLayoutUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Insights/InsightsUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/More/FeeItemEditUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/More/LookupManagementUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/More/OrderEditRenamedCategoryUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/More/OrderSourceEditUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/CampaignsAdaptiveLayoutUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/DashboardAdaptiveLayoutUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/OrderEditDraftRotationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/OrdersAdaptiveLayoutUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/OrdersSelectionUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/RootNavigationContinuityUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/RootNavigationLoadFailureUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/RootNavigationReadableWidthUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/RootNavigationScenarioUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/SettingsLanguageUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Detail/AISummaryUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Detail/MergeFlowUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Detail/OrderDetailMoreMenuUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Detail/OrderDetailUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Detail/PhotoViewerUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Edit/OrderEditAddOptionUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Edit/OrderEditCreateUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Edit/OrderEditDateRowUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Edit/OrderEditDirtyUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Edit/OrderEditKeyboardDismissUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Filters/OrderCategoryPickerLargeUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Filters/OrderCategoryPickerUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Filters/OrderFilterSheetLargeUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Filters/OrderFilterSheetUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Filters/OrdersPaymentMethodMenuUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderEditRotationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrdersLoadFailureUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrdersNavigationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrdersUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Regular/OrdersRegularAccessibilitySizeUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Regular/OrdersRegularClearFiltersUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Regular/OrdersRegularColumnScopeUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Regular/OrdersRegularColumnWidthUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Regular/OrdersRegularSearchBarUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/BLUITestConfigurationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/DashboardOrientationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/InsightsOrientationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/OrdersOrientationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/RootNavigationOrientationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/FxUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/OptionPickerCurrencyUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/QuoteUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/RootNavigationToolLoadUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/SettingsGoalInputUITests.swift
  - apps/ios/CLAUDE.md
  - apps/ios/README.md
-->

---
### Requirement: Lookup item management operations are preserved across platforms

The screens SHALL allow the user to add, rename or edit, and delete lookup items on iOS and iPadOS. The operations and their validation SHALL behave identically on both. Categories and reconciliation statuses SHALL be managed by one shared management store, and payment methods, order sources and fee items SHALL each have their own management store, which also holds the forms opened from its screen.

Every operation SHALL be written to the shared database first, and every list derived from lookup data (the management list and the order editor's selectable values) SHALL show the change only after that write has been committed. A failed write SHALL leave those lists exactly as they were before the operation, so that no consumer can select a value the database does not hold. How the change reaches the other consumers follows the requirement "Lookup data has a single source shared by every consumer".

A failed delete, and an edit form that cannot be opened because the item cannot be read or no longer exists, SHALL be reported as a one-time notice that the user dismisses and that disappears once dismissed. A failed add, rename or edit SHALL be stated on the form it was submitted from, which stays open with the user's input as required by the `shared-presentation-store` requirement "A form backed by a shared store closes only after its write has succeeded". A failed payment method correction, whether reading the affected orders or the atomic write fails, SHALL be stated on the payment method form in the same way, and SHALL leave both the payment method and the orders unchanged. None of these SHALL be written to the load-failure message shown above the list, which is reserved for a failed read of the list, whether or not the list already shows items.

#### Scenario: Add a lookup item

- **WHEN** the user activates the toolbar add control and confirms a non-empty, trimmed name, and the write succeeds
- **THEN** the item is stored, the form closes, and the item appears in the list

#### Scenario: Rename a lookup item

- **WHEN** the user triggers rename on an item and confirms a non-empty name different from the original, and the write succeeds
- **THEN** the item is renamed, the form closes, and orders referencing the old name are updated

#### Scenario: Delete a lookup item

- **WHEN** the user triggers delete on an item, confirms, and the write succeeds
- **THEN** the item is removed from the database and from the list

#### Scenario: A failed operation leaves the list unchanged and states which operation failed

- **WHEN** the database rejects the write of an add, rename, delete, or payment method correction, or reading the orders affected by a payment method correction fails
- **THEN** the list and every consumer's selectable values are unchanged, the failure is stated where the table says, and no message is added above the list

##### Example: failure messages per operation

| Operation | List after failure | Where the failure is stated | Message |
| --------- | ------------------ | --------------------------- | ------- |
| add "手工藝品" to categories ["服飾"] | ["服飾"] | the add form, which stays open with "手工藝品" | 新增失敗，請稍後再試。 |
| rename "服飾" to "衣著" in ["服飾"] | ["服飾"], orders still reference "服飾" | the rename form, which stays open with "衣著" | 重新命名失敗，請稍後再試。 |
| delete "服飾" from ["服飾"] | ["服飾"] | a one-time notice | 刪除失敗，請稍後再試。 |
| correct "信用卡" to bank transfer, the atomic write fails | 信用卡 keeps its previous flags, orders unchanged | the payment method form, which stays open with the edited flags | 付款方式編輯失敗，請稍後再試。 |
| correct "信用卡", reading the affected orders fails | 信用卡 keeps its previous flags, orders unchanged | the payment method form, which stays open with the edited flags | 付款方式編輯失敗，請稍後再試。 |

#### Scenario: A rename writes the stored lookup and the stored orders in one transaction

- **WHEN** the user renames a lookup item
- **THEN** the stored lookup and every stored order that references the old name are updated in a single transaction, so either both reflect the new name or, if the write fails, both keep their previous state; on failure the list and every consumer still show the previous values, and the rename form stays open and states that the rename failed

##### Example: renames with a failing write

| Stored categories before | Stored orders before | Rename | Stored categories after | Stored orders after |
| ------------------------ | -------------------- | ------ | ----------------------- | ------------------- |
| ["服飾"] | A: 服飾 | 服飾 → 衣著 | ["服飾"] | A: 服飾 |
| ["服飾", "衣著"] | A: 服飾, B: 衣著 | 服飾 → 衣著 | ["服飾", "衣著"] | A: 服飾, B: 衣著 |

##### Example: a rename onto an existing name that succeeds

- **GIVEN** the stored categories are ["服飾", "衣著"] and order A references "服飾"
- **WHEN** the user renames "服飾" to "衣著" and the write succeeds
- **THEN** the stored categories are ["衣著"] and order A references "衣著"

#### Scenario: A notice that arrives while a form is open appears after the form closes

- **WHEN** a delete fails after the user has opened an add or edit form on the same screen
- **THEN** the notice is held until the form has closed and is then shown once; one that arrives while no form is open is shown immediately

##### Example: a delete that fails while the add form is open

- **GIVEN** the categories are ["服飾"], the user has confirmed deleting 服飾, and the user opens the add form before the write returns
- **WHEN** the write fails and the user then cancels the add form
- **THEN** the form shows no message about the delete, the notice 刪除失敗，請稍後再試。 appears after the form has closed, and the list stays ["服飾"]

#### Scenario: Dismissing a failure notice clears it

- **WHEN** the user dismisses a failure notice
- **THEN** the notice is gone, and it does not reappear on later successful operations

#### Scenario: The initial load failure stays above the list

- **WHEN** the screen's initial load of a lookup kind fails
- **THEN** the load-failure message is shown above the list until a later load succeeds, including while a retry is running

#### Scenario: iOS swipe-to-delete is retained

- **WHEN** the user swipes an item row on iOS or iPadOS
- **THEN** the swipe actions for delete and rename are available for categories and reconciliation statuses, and the swipe actions for delete and edit are available for payment methods, order sources and fee items

---
### Requirement: Payment method cardless indicator

For the payment method kind, the screen SHALL display a "cardless" badge on each item flagged as cardless and SHALL display an explanatory note describing the cardless behavior. The badge and note SHALL be present on all platforms.

#### Scenario: Cardless payment method shows badge and note

- **WHEN** the payment method management screen is shown and at least one method is flagged cardless
- **THEN** each cardless method row displays the "無卡" badge and the screen displays the explanatory note about the cardless discount and top-up fields


<!-- @trace
source: lookup-management-macos-card-style
updated: 2026-05-24
code:
  - .agents/skills/spectra-discuss/SKILL.md
  - .agents/skills/spectra-drift/SKILL.md
  - .agents/skills/spectra-ingest/SKILL.md
  - .agents/skills/spectra-apply/SKILL.md
  - .agents/skills/spectra-propose/SKILL.md
  - apps/apple/BuyLedger/Features/Lookups/LookupManagementView.swift
-->

---
### Requirement: Lookup item count and empty state

The screen SHALL display the count of created items, and SHALL display an empty state with the kind-specific title and description when no items exist. Until the first successful read, the screen SHALL show neither the count nor the empty state, because it does not know yet whether items exist.

#### Scenario: Count is displayed

- **WHEN** the management screen is shown with one or more items
- **THEN** the screen displays the number of created items

#### Scenario: Empty state when no items exist

- **WHEN** the management screen is shown with no items
- **THEN** the screen displays the kind-specific empty title and description

#### Scenario: Items have not been read yet

- **WHEN** the management screen is shown before the first read succeeds, whether the read is still running or has failed
- **THEN** the screen shows neither a count nor the empty title and description

##### Example: the first read fails

- **GIVEN** the first read of the categories fails
- **WHEN** the category management screen is shown
- **THEN** the screen shows only the load-failure message, and shows no count and no empty category title

---
### Requirement: Reconciliation status is a managed lookup kind

The lookup management screen SHALL support reconciliation status as a managed kind, with the same add, rename, and delete operations and the same presentation (system List on iOS and iPadOS) as the existing order source, category, and payment method kinds. Adding a reconciliation status SHALL use a medium-height name editor sheet (matching the add-payment-method interaction), not a plain alert. Renaming a reconciliation status SHALL update orders that reference the old value.

#### Scenario: Add a reconciliation status via the medium sheet

- **WHEN** the user activates the add control on the reconciliation status management screen and confirms a non-empty, trimmed name in the medium-height sheet
- **THEN** the status is added through the management feature and appears in the list

#### Scenario: Rename a reconciliation status cascades to orders

- **WHEN** the user renames a reconciliation status to a non-empty name different from the original
- **THEN** the status is renamed through the management feature and orders referencing the old status value are updated to the new value

#### Scenario: Delete a reconciliation status

- **WHEN** the user triggers delete on a reconciliation status
- **THEN** the status is removed through the management feature

#### Scenario: Empty state when no reconciliation statuses exist

- **WHEN** the reconciliation status management screen is shown with no items
- **THEN** the screen displays the reconciliation-status empty title and description

---
### Requirement: Payment method bank-transfer indicator

For the payment method kind, the screen SHALL display a "bank transfer" (銀行匯款) badge on each item flagged as bank transfer, in addition to the existing cardless badge. A payment method flagged as both cardless and bank transfer SHALL display both badges. The badges SHALL be present on all platforms.

#### Scenario: Bank-transfer payment method shows the badge

- **WHEN** the payment method management screen is shown and at least one method is flagged bank transfer
- **THEN** each bank-transfer method row displays the "銀行匯款" badge

#### Scenario: A method flagged both cardless and bank transfer shows both badges

- **WHEN** a payment method is flagged both cardless and bank transfer
- **THEN** its row displays both the "無卡" and "銀行匯款" badges


<!-- @trace
source: order-reconciliation-status
updated: 2026-05-29
code:
  - apps/apple/BuyLedger/Features/Lookups/LookupManagementFeature.swift
  - apps/apple/BuyLedger/Core/Persistence/PaymentMethodPersistence.swift
  - apps/apple/BuyLedger/Features/Orders/Components/OptionPickerSheet.swift
  - apps/apple/BuyLedger/Core/Dependencies/OrderRepository.swift
  - apps/apple/BuyLedger/Features/More/MoreView.swift
  - apps/apple/BuyLedger/Features/Orders/Components/PaymentMethodEditorSheet.swift
  - apps/apple/BuyLedger/Features/Orders/OrdersFeature.swift
  - apps/apple/BuyLedger/Core/Dependencies/PaymentMethodRepository.swift
  - apps/apple/BuyLedger/Core/Persistence/PaymentMethodRecord.swift
  - apps/apple/BuyLedger/Features/Lookups/LookupKind.swift
  - apps/apple/BuyLedger/Core/Persistence/OrderRecord.swift
  - apps/apple/BuyLedger/Core/Domain/LedgerOrder+Samples.swift
  - apps/apple/BuyLedgerTests/PaymentMethodPersistenceTests.swift
  - apps/apple/BuyLedger/Core/Domain/PaymentMethodInfo.swift
  - apps/apple/BuyLedger/Core/Persistence/BuyLedgerSchema.swift
  - apps/apple/BuyLedger/Features/Lookups/LookupManagementView.swift
  - apps/apple/BuyLedger/Core/Persistence/PersistenceContainer.swift
  - apps/apple/BuyLedger/Core/Domain/LedgerOrder.swift
  - apps/apple/BuyLedger/Features/Orders/Components/LookupItemEditorSheet.swift
  - apps/apple/BuyLedgerTests/OrderEditFeatureTests.swift
  - apps/apple/BuyLedger/Features/Orders/OrderEditView.swift
  - apps/apple/BuyLedgerTests/RootFeatureTests.swift
  - apps/apple/BuyLedgerTests/SnapshotTests.swift
  - apps/apple/BuyLedger/Features/Orders/OrderEditFeature.swift
  - apps/apple/BuyLedgerTests/OrderPersistenceTests.swift
  - apps/apple/BuyLedger/Core/Persistence/OrderPersistence.swift
  - apps/apple/BuyLedgerTests/OrderCalculationTests.swift
  - apps/apple/BuyLedger/Core/Dependencies/VerificationStatusRepository.swift
  - apps/apple/BuyLedgerTests/OrdersFeaturePerformanceTests.swift
  - apps/apple/BuyLedger/Features/App/RootFeature.swift
  - apps/apple/BuyLedgerTests/LookupManagementFeatureTests.swift
  - apps/apple/BuyLedger/Core/Persistence/VerificationStatusRecord.swift
  - apps/apple/BuyLedgerTests/OrdersFeatureTests.swift
  - apps/apple/BuyLedger/Core/Persistence/VerificationStatusPersistence.swift
-->

---
### Requirement: Payment method editing via the editor sheet

For the payment method kind, the per-item edit action SHALL be labeled "編輯" and SHALL present the payment method editor pre-filled with the item's current name, cardless flag, and bank-transfer flag. Confirming SHALL apply the edited name and flags authoritatively: changing the name SHALL rename the item and cascade to orders referencing the old name, and the cardless and bank-transfer flags SHALL be set to exactly the user's selection, including clearing a previously-set flag. The edit action SHALL be available from every per-item entry point that previously offered rename (iOS swipe, iOS context menu). The category and reconciliation status kinds SHALL retain the rename-only action labeled "重新命名"; the order source and fee item kinds offer "編輯" through their own editors. The payment method editor SHALL NOT offer a cash-on-delivery flag.

Applying flags authoritatively SHALL extend to orders already using the payment method. The flags govern how an order's finances are computed, so leaving existing orders on the previous flags would keep computing them from a state the user has just corrected. Existing orders SHALL therefore be recomputed using the same normalization the order editor applies, and SHALL be written together with the lookup update so that a failure applies neither.

The orders recomputed SHALL be the stored orders that use the payment method when the write runs, read inside the same transaction as the lookup update, so that the recomputation never overwrites an order with values read earlier and does not depend on whether the orders have been loaded into memory. Once the write has been committed, every screen that shows those orders SHALL show the recomputed orders after it has applied the read that follows the write, as defined by the requirement "Lookup data has a single source shared by every consumer"; an open order form SHALL keep what the user entered.

Because recomputation rewrites stored values of existing orders and cannot be undone, it SHALL be confirmed before it runs. The confirmation SHALL state how many stored orders use the payment method when the edit is requested. Declining SHALL leave both the orders and the lookup flags unchanged, so that the lookup and the orders never disagree. An edit that leaves the flags unchanged, or that no stored order uses, SHALL be written without confirmation.

#### Scenario: Edit a payment method's name and flags

- **WHEN** the user activates "編輯" on a payment method, changes its name, and confirms
- **THEN** the payment method is renamed, orders referencing the old name are updated, and its cardless and bank-transfer flags reflect the user's selection

#### Scenario: The editor has no cash-on-delivery flag

- **WHEN** the user activates "編輯" on a payment method
- **THEN** the editor offers the name, the cardless flag, and the bank-transfer flag, and no cash-on-delivery flag

#### Scenario: Confirmation states the blast radius

- **WHEN** a flag change would affect existing orders
- **THEN** the confirmation states the number of orders that will be recomputed

#### Scenario: Declining leaves everything unchanged

- **WHEN** the user declines the recomputation confirmation
- **THEN** neither the orders nor the payment method's flags are changed

#### Scenario: Recomputation and lookup update are atomic

- **WHEN** persistence fails while recomputing affected orders
- **THEN** neither the orders nor the payment method's flags are changed

#### Scenario: Clearing the cardless flag clears dependent amounts

- **WHEN** the user clears the cardless flag on a payment method that orders already use, and confirms
- **THEN** those orders' cardless deduction and supplement amounts become zero, matching what the order editor would produce

#### Scenario: Recomputation reads the orders stored when the write runs

- **WHEN** the user confirms a flag change on a payment method
- **THEN** the orders recomputed are the stored orders using that payment method at the time of the write, including any that are not held in memory

##### Example: orders not yet loaded into memory

- **GIVEN** stored orders A and B use "無卡" with cardless deductions of 100 and 50, 無卡 has the cardless flag, and the in-memory orders are empty because loading has not finished
- **WHEN** the user clears the cardless flag on 無卡, the confirmation states 2 orders, and the user confirms
- **THEN** stored orders A and B are both recomputed with their cardless deduction and supplement amounts set to zero, and 無卡 no longer has the cardless flag




---
### Requirement: Lookup data has a single source shared by every consumer

The five lookup kinds (order source together with its fee and accepted payment method configuration, category, payment method, reconciliation status, and fee item) SHALL have the shared database as their one source, rather than being maintained as copies by each feature that reads them. A consumer SHALL derive its view of a lookup kind from the latest read of that source, and SHALL read it again after every committed change of the ledger.

Only the lookup repository of the shared data module SHALL write lookup data. The management stores SHALL use it for every operation, and the order editor's store SHALL use only its operations that add an option. A screen that offers lookup values SHALL read the five kinds in one storage read. Within that read, a kind whose read fails SHALL keep the values the screen already has while the other kinds are replaced, and the orders SHALL still be shown. No screen SHALL hand its copy of the lookup values to another screen.

A lookup write SHALL change the lookup item, every order source configuration that refers to it, and every order that refers to it in one transaction, so that a change of one kind that alters another kind's configuration (such as deleting a payment method an order source accepts) reaches every consumer with the same read. When any part of the write fails, the whole write SHALL fail and leave the database unchanged.

Consistency SHALL NOT depend on hand-written synchronization between copies. A management screen SHALL NOT tell other features which names or orders its write changed; the consumers that hold orders or the catalog in memory SHALL read them again as defined by the `shared-ledger-database` requirement "Every change of the ledger content advances one change sequence", so that a derived list that unions lookup values with values used by orders does not contain the old name once that read has been applied.

#### Scenario: Renaming reaches every consumer once the write succeeds

- **WHEN** a lookup item of any kind is renamed and the write succeeds
- **THEN** the management list, the order editor's selectable values for that kind and the orders that referenced the old value show the new name once each of them has applied the read that follows the write

##### Example: renaming a reconciliation status

- **GIVEN** the reconciliation statuses are ["待對帳"] and the stored order A1 has the reconciliation status "待對帳"
- **WHEN** the user renames "待對帳" to "對帳中" on the management screen and the write succeeds
- **THEN** the stored order A1 has the reconciliation status "對帳中", and after the read that follows the write the management list shows ["對帳中"]

#### Scenario: A rename never leaves the old name reachable

- **WHEN** a lookup item is renamed and a selectable list unions lookup values with values already used by orders
- **THEN** that list does not contain the old name once the read that follows the write has been applied

#### Scenario: A failed rename rewrites no orders

- **WHEN** the database rejects a rename
- **THEN** the stored orders and the in-memory orders still reference the old name, and no consumer reads the ledger again because of it

#### Scenario: Adding inside the order editor is visible in management

- **WHEN** the user adds a lookup item from within the order editor
- **THEN** the item appears on that kind's management screen without relaunching the app

#### Scenario: Lookup values are available without visiting their management screens

- **GIVEN** the stored categories are ["服飾", "美妝"]
- **WHEN** the app launches and the user opens a new order editor as soon as the orders have loaded, without visiting the categories management screen
- **THEN** the editor's category list contains 服飾 and 美妝

#### Scenario: One kind fails to read

- **WHEN** a screen that already shows categories and reconciliation statuses reads the lookups again, and only the reconciliation statuses fail
- **THEN** the screen shows the categories of the new read, keeps the reconciliation statuses it had, and still shows the orders

#### Scenario: Deleting removes the value from every consumer

- **WHEN** a lookup item is deleted and the write succeeds
- **THEN** the order editor no longer offers it as a selectable value

---
### Requirement: Adding a lookup kind is a compile-time obligation

The lookup-kind type SHALL cover the kinds that orders reference by name: order source, category, payment method, and reconciliation status. The differences between these kinds, namely how an order references a value of that kind and how an order is rewritten when that value is renamed, SHALL be expressed on the lookup-kind type itself as exhaustive mappings, so that introducing a new kind fails to compile until those differences are supplied. Fee items SHALL NOT be a case of the lookup-kind type, because their rename and merge rewrite fee entries by a combination rule rather than by replacing a name.

Consumers SHALL NOT branch on lookup kind to perform these operations; they SHALL delegate to the kind. Introducing a new kind SHALL NOT require the app coordinator to hold lookup values or to pass on a lookup write.

Which table each lookup kind reads and writes SHALL be dispatched in one place inside the shared data module, as an exhaustive mapping over the kinds, so that a management store does not repeat a branch over the kinds for each operation. The shared management store SHALL accept only the kinds it manages, category and reconciliation status, so that it cannot be created for a kind that has its own management store. Renaming through that dispatch SHALL likewise cover only category and reconciliation status: order sources and payment methods SHALL be renamed only through the writes of their own editors, so that no entry point renames them without carrying their configuration.

#### Scenario: A new kind does not compile until its differences are supplied

- **WHEN** a new lookup kind is added to the lookup-kind type
- **THEN** compilation fails until that kind supplies how orders reference it, how orders are rewritten on rename, and which table it reads and writes

#### Scenario: Cascade contains no per-kind branching at the call site

- **WHEN** the cascade that rewrites orders after a rename is inspected
- **THEN** it delegates to the lookup kind and contains no branch over the set of kinds

---
### Requirement: Payment method classification lookup tolerates duplicate names

The payment method classification shown on the management screen and used to pre-fill the payment method editor SHALL be read through a single lookup by name over the payment methods that were read. The lookup SHALL NOT assume that payment method names are unique, because data imported from an earlier version can contain names that are canonically equivalent in Unicode but differ in their bytes; when several entries share a name, it SHALL use the first entry in the stored order. A name with no entry SHALL read as having no classification flags set.

#### Scenario: Duplicate payment method names do not terminate the screen

- **WHEN** the stored payment methods contain two entries with the same name
- **THEN** the management screen lists the payment methods and shows the classification badges of the first entry for that name, without terminating

##### Example: classification lookup by name

| Stored entries (in order) | Looked-up name | Flags read |
| ------------------------- | -------------- | ---------- |
| 匯款 (bank transfer), 匯款 (cardless) | 匯款 | bank transfer only |
| 信用卡 (none) | 信用卡 | none |
| 信用卡 (none) | 貨到付款 | none |

---
### Requirement: Fee items have their own management screen

The app SHALL let the user manage fee items on their own lookup management screen with add, edit and delete operations, listed in name order and presented like the other lookup screens. Adding or editing a fee item SHALL present an editor with the name, the calculation (fixed amount or rate), the rate base (shown only for a rate), the rounding mode, the default value (entered as a percentage for a rate and as a TWD amount for a fixed amount), and whether the item is applied to new orders. The editor SHALL reject an empty name, a rate outside 0 to 100 percent, a negative fixed amount, and, when adding, a name that another fee item already uses, and SHALL keep the editor open with the reason shown; renaming onto an existing name follows the merge requirement instead. Changing the calculation of a fee item that any order source configuration refers to SHALL be refused, and the editor SHALL name the order sources that refer to it, so that a configured rate is never read as an amount or the reverse. A failed write SHALL be reported as for the other lookup operations: a failed add or edit on the editor, which stays open with the input, and a failed delete as a one-time notice.

#### Scenario: Add a fee item

- **WHEN** the user adds the fee item 包材費 as a fixed amount of 30 applied to new orders and confirms
- **THEN** 包材費 appears in the fee item list as a fixed amount of 30 applied to new orders

#### Scenario: Invalid values keep the editor open

- **WHEN** the user enters a rate of 120 percent and confirms
- **THEN** the fee item is not saved, the editor stays open, and it states that the rate must be between 0 and 100 percent

#### Scenario: A referenced fee item keeps its calculation

- **WHEN** 蝦皮 is configured with 平台手續費 5% and the user tries to change 平台手續費 from a rate to a fixed amount
- **THEN** the change is refused, the editor states that 蝦皮 uses 平台手續費, and 平台手續費 stays a rate

#### Scenario: Empty fee item list

- **WHEN** the fee item management screen is shown with no fee items
- **THEN** the screen shows the fee item empty title and description instead of an empty list

---
### Requirement: Order sources carry fees and accepted payment methods

For the order source kind, the per-item edit action SHALL be labeled "編輯" and SHALL present an order source editor with the name, the fees configured on the order source, and the payment methods it accepts, each with its own fees. Each configured fee SHALL name an existing fee item and carry a value entered the same way as that fee item's default value. Confirming SHALL write the name and the whole configuration together; a changed name SHALL cascade to orders referencing the old name as the rename action does today. The editor SHALL offer only existing fee items and existing payment methods, and SHALL NOT list the same payment method twice in the accepted list. A fee item SHALL NOT appear both in the order source's own fees and under any of its accepted payment methods, and SHALL appear at most once in each of those lists, so that bringing in fees, which applies the order source's own fees and the fees of one payment method, never has two sources for the same name. Different accepted payment methods MAY each carry the same fee item.

#### Scenario: Configure a platform fee and an accepted payment method

- **WHEN** the user edits 蝦皮, adds 平台手續費 5%, adds the accepted payment method 信用卡 with 金流手續費 2%, and confirms
- **THEN** 蝦皮 stores the fee 平台手續費 0.05 and accepts 信用卡 with 金流手續費 0.02

#### Scenario: Each accepted payment method carries its own value of the same fee item

- **WHEN** the user edits 蝦皮 to accept 信用卡 with 金流手續費 2% and 蝦皮錢包 with 金流手續費 1%, and confirms
- **THEN** the write succeeds, and 信用卡 keeps 金流手續費 0.02 while 蝦皮錢包 keeps 金流手續費 0.01

#### Scenario: A fee item on both the order source and a payment method is refused

- **WHEN** 蝦皮 has 平台手續費 5% on the order source and a write would also put 平台手續費 under its accepted payment method 信用卡
- **THEN** the editor does not offer 平台手續費 under 信用卡, the write is refused, and 蝦皮 keeps its previous configuration

#### Scenario: A failed configuration write leaves the source unchanged

- **WHEN** the database rejects the write of an order source edit
- **THEN** the order source keeps its previous name and configuration, and the editor stays open with the input and states that the edit was not saved

---
### Requirement: Renaming an order source or fee item onto an existing name asks before merging

Renaming an order source or a fee item SHALL update its name in place and keep its configuration. When the new name is already used by another item of the same kind, the app SHALL state that the name already exists and ask whether to merge, and SHALL leave every lookup, configuration and order unchanged when the user declines. An edit that changes the name together with other settings SHALL be written as one change, and when it merges, the renamed item's settings and configuration SHALL be the values submitted from the editor.

Merging order sources SHALL make the orders that referenced the renamed source reference the existing one, and SHALL combine the two configurations as a union of their fees and accepted payment methods: a fee present in both sources' own fees keeps the existing source's value, and an accepted payment method present on both keeps the existing source's fee values and gains the renamed source's fees for the fee items it lacks. When the same fee item sits in the order source's own fees on one side and under an accepted payment method on the other, the existing source's placement and value SHALL be kept and the renamed source's SHALL be dropped, so that the merged configuration still meets the requirement "Order sources carry fees and accepted payment methods". The merge confirmation SHALL state this rule.

Merging fee items whose calculations differ SHALL be refused when either item is referred to by any order source configuration, and the app SHALL name those order sources, for the same reason a referenced fee item keeps its calculation. Otherwise the app SHALL ask in one confirmation, which states that the name already exists, whether to merge keeping the existing item's settings, merge using the renamed item's settings, or cancel; the two questions are not asked in two consecutive confirmations. It SHALL rename the references in order source configurations: where one list (the order source's own fees, or the fees of one accepted payment method) has both, the existing name's value SHALL be kept; where the existing name sits in the order source's own fees and the renamed one under an accepted payment method, or the other way round, the existing name's placement and value SHALL be kept and the renamed one SHALL be dropped, as when merging order sources. It SHALL also rename the entries on orders. An order that then has two entries with the same name SHALL get one entry by the combination rule of the requirement "Renaming or deleting lookup items propagates to configurations and orders", so that the order's total cost is unchanged.

Payment methods, categories and reconciliation statuses SHALL keep their existing rename behavior.

#### Scenario: Renaming without a collision keeps the configuration

- **WHEN** the user renames the order source 蝦皮, which has 平台手續費 5% and accepts 信用卡, to 蝦皮購物
- **THEN** 蝦皮購物 has 平台手續費 5% and accepts 信用卡, and orders that referenced 蝦皮 now reference 蝦皮購物

#### Scenario: Declining the merge changes nothing

- **WHEN** the user renames 蝦皮商城 to the existing name 蝦皮 and declines the merge
- **THEN** both order sources, their configurations, and all orders are unchanged

#### Scenario: Merging order sources takes the union

- **GIVEN** 蝦皮 has 平台手續費 5% and accepts 信用卡 with 金流手續費 2%, and 蝦皮商城 has 平台手續費 6% and accepts 信用卡 with 金流手續費 2.5% and 蝦皮錢包 with 金流手續費 1%
- **WHEN** the user renames 蝦皮商城 to 蝦皮 and confirms the merge
- **THEN** 蝦皮 has 平台手續費 5% and accepts 信用卡 with 金流手續費 2% and 蝦皮錢包 with 金流手續費 1%, and orders that referenced 蝦皮商城 now reference 蝦皮

#### Scenario: A payment method accepted by both sources gains the fees it lacks

- **GIVEN** 蝦皮 accepts 信用卡 with 金流手續費 2%, and 蝦皮商城 accepts 信用卡 with 金流手續費 2.5% and 包材費 10
- **WHEN** the user renames 蝦皮商城 to 蝦皮 and confirms the merge
- **THEN** 蝦皮 accepts 信用卡 with 金流手續費 2% and 包材費 10

#### Scenario: Merging fee items keeps the existing name's placement within an order source

- **GIVEN** 平台手續費 and 平台費 are both rates on the charged amount, and 蝦皮 has 平台手續費 5% on the order source and accepts 信用卡 with 平台費 1%
- **WHEN** the user renames 平台費 to 平台手續費, and chooses to merge keeping the existing item's settings
- **THEN** 蝦皮 has 平台手續費 5% on the order source, and 信用卡 has no 平台手續費 entry

#### Scenario: Merging fee items with different calculations is refused while referenced

- **WHEN** 平台手續費 is a rate that 蝦皮 refers to, 平台費 is a fixed amount, and the user renames 平台費 to 平台手續費 and confirms the new name
- **THEN** no merge confirmation is offered, the editor states that 蝦皮 uses 平台手續費, and both fee items and all orders are unchanged

#### Scenario: A merge that would change a referenced calculation through the editor is refused

- **GIVEN** 平台手續費 is a rate that 蝦皮 refers to, and 平台費 is a rate that no order source refers to
- **WHEN** the user renames 平台費 to 平台手續費, changes its calculation to a fixed amount in the same edit, and confirms
- **THEN** no merge confirmation is offered, the editor states that 蝦皮 uses 平台手續費, and both fee items and all orders are unchanged

#### Scenario: Merging fee items combines same-name entries on an order

- **WHEN** the user renames the fee item 金流費 to the existing 金流手續費, and chooses to merge keeping the existing item's settings
- **THEN** each order that had both entries has a single 金流手續費 entry as in the table, and its total cost is unchanged

##### Example: combined entries for an order with charged amount 1770

| 金流費 entry | 金流手續費 entry | Combined 金流手續費 entry |
| --- | --- | --- |
| rate 0.005 on the charged amount, unrounded | rate 0.02 on the charged amount, unrounded | rate 0.025 on the charged amount, unrounded |
| fixed 10, unrounded | rate 0.02 on the charged amount, unrounded (35.4) | fixed 45.4, unrounded |
| rate 0.005 on the charged amount, round down (8) | rate 0.02 on the charged amount, round down (35) | fixed 43, unrounded |

<!-- @trace
source: 02-fee-items-and-lookups
updated: 2026-11-20
code:
  - apps/ios/BuyLedger/App/Testing/BLUITestHarness.swift
  - apps/ios/BuyLedger/App/Testing/Configuration/BLUITestConfiguration.swift
  - apps/ios/BuyLedger/App/Testing/Overrides/DependencyValues+BLUITestLookupOverrides.swift
  - apps/ios/BuyLedger/App/Testing/Overrides/DependencyValues+BLUITestOverrides.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestCategoryFilterSeed.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestLargeCategoryFilterSeed.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedAnalytics.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedCampaigns.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedCategoryFilter.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+Analytics.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+Builders.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+Campaigns.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+CategoryFilter.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+CategoryFilterLarge.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+Fees.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+Orders.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedLargeCategoryFilter.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedOrderBuilder.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedOrderValues.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedOrders.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedProfile.swift
  - apps/ios/BuyLedger/Core/Domain/AcceptedPaymentMethod.swift
  - apps/ios/BuyLedger/Core/Domain/FeeBaseAmounts.swift
  - apps/ios/BuyLedger/Core/Domain/FeeCalculation.swift
  - apps/ios/BuyLedger/Core/Domain/FeeEntryOrigin.swift
  - apps/ios/BuyLedger/Core/Domain/FeeItemInfo.swift
  - apps/ios/BuyLedger/Core/Domain/FeeItemValue.swift
  - apps/ios/BuyLedger/Core/Domain/FeeRateBase.swift
  - apps/ios/BuyLedger/Core/Domain/FeeRounding.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrder.swift
  - apps/ios/BuyLedger/Core/Domain/LookupNameOrdering.swift
  - apps/ios/BuyLedger/Core/Domain/OrderFeeEntry.swift
  - apps/ios/BuyLedger/Core/Domain/OrderFeeEntryCombination.swift
  - apps/ios/BuyLedger/Core/Domain/OrderFeeEntryResolution.swift
  - apps/ios/BuyLedger/Core/Domain/OrderFeeEntryResolver.swift
  - apps/ios/BuyLedger/Core/Domain/OrderMerge.swift
  - apps/ios/BuyLedger/Core/Domain/OrderSourceInfo.swift
  - apps/ios/BuyLedger/Core/Extensions/Decimal+Extensions.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/BuyLedgerDatabase.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/BuyLedgerSchema.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/FeeBackfill.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/FeeBackfillMigration.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/FeeBackfillRecords.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/PersistenceContainer.swift
  - apps/ios/BuyLedger/Core/Persistence/Records/FeeItemRecord.swift
  - apps/ios/BuyLedger/Core/Persistence/Records/OrderRecord.swift
  - apps/ios/BuyLedger/Core/Persistence/Records/OrderSourceRecord.swift
  - apps/ios/BuyLedger/Core/Persistence/Records/PersistedAcceptedPaymentMethod.swift
  - apps/ios/BuyLedger/Core/Persistence/Records/PersistedFeeEntry.swift
  - apps/ios/BuyLedger/Core/Persistence/Records/PersistedFeeItemValue.swift
  - apps/ios/BuyLedger/Features/App/Presentation/Root/RootFeature.swift
  - apps/ios/BuyLedger/Features/Campaigns/Presentation/CampaignEdit/CampaignEditFeature.swift
  - apps/ios/BuyLedger/Features/Campaigns/Presentation/CampaignEdit/CampaignEditView.swift
  - apps/ios/BuyLedger/Features/Campaigns/Presentation/CampaignPresentation/CampaignPresentationFeature.swift
  - apps/ios/BuyLedger/Features/Campaigns/Presentation/CampaignPresentation/CampaignPresentationQueue.swift
  - apps/ios/BuyLedger/Features/Campaigns/Presentation/Root/CampaignView.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/FeeItemRecords.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/LookupRecordDispatch.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/LookupService.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/NameLookupRecords.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/OrderSourceRecords.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/PaymentMethodRecords.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemCollisionPolicy.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemReferences.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemRejection.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemRules.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemViolation.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemWriteOutcome.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/FeeItemWriteResult.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/LookupCatalog.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/LookupCatalogKind.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/LookupManagedKind.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceCollisionPolicy.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceConfigurationRules.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceConfigurationViolation.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceInfo+FeeItemReferenceRewriting.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceInfo+Merging.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceInfo+PaymentMethodReferenceRewriting.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceMerging.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceRejection.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/OrderSourceWriteOutcome.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/PaymentMethodReferences.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/SharedKey+LookupCatalog.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/FeeItemRejection+Message.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/FeeItemRejectionMessage.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupAlerts.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupItemList.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupItemOperations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupItemRowAction.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupNameEditorSheet.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupNotice.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupPresentationQueue.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupWriteFailure.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/OrderSourceConfigurationViolation+Message.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/OrderSourceRejection+Message.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemEditForm/FeeItemEditFormFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemEditForm/FeeItemEditFormSheet.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemEditForm/FeeItemEditSubmission.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemManagement/FeeItemManagementFeature+Destination.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemManagement/FeeItemManagementFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemManagement/FeeItemManagementPresentations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemManagement/FeeItemManagementView.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemManagement/FeeItemOperations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Formatting/FeeCalculation+Presentation.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Formatting/FeeRateBase+Presentation.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Formatting/FeeRounding+Presentation.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/LookupCatalog/LookupCatalogFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/AcceptedPaymentMethodDraft.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/AcceptedPaymentMethodRow.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/OrderSourceEditFormFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/OrderSourceEditFormSheet.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/OrderSourceEditProblem.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/OrderSourceEditSubmission.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/OrderSourceFeeDraft.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/OrderSourceFeeRow.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/PaymentFeeRow.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceManagement/OrderSourceManagementFeature+Destination.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceManagement/OrderSourceManagementFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceManagement/OrderSourceManagementPresentations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceManagement/OrderSourceManagementView.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodCorrection/PaymentMethodCorrectionFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodManagement/PaymentMethodManagementFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodManagement/PaymentMethodManagementPresentations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodManagement/PaymentMethodManagementView.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/LookupManagementFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/Views/LookupManagementPresentations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/Views/LookupManagementView.swift
  - apps/ios/BuyLedger/Features/More/Presentation/Root/MoreFeature.swift
  - apps/ios/BuyLedger/Features/More/Presentation/Root/MoreView.swift
  - apps/ios/BuyLedger/Features/Orders/Data/OrderService.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderCategoryPicker/OrderCategoryPickerFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderCategoryPicker/OrderCategoryPickerSheet.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/Models/OrderDraft+WriteResult.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/Operations/OrderEditOperations.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/OrderEditFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/Views/OrderEditView.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderFilter/OrderFilterFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderFilter/Views/OrderFilterSheet.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Operations/OrdersFilterOperations.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/OrderListFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Queries/OrdersListQuery.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Views/OrdersCompactListView.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderMerge/OrderMergeCandidateSheet.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderMerge/OrderMergeFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderWrites/OrderWritesFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderWrites/OrdersCascadeOperations.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderWrites/OrdersCascadeRequest.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrdersPresentation/OrdersPresentationFeature+Destination.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrdersPresentation/OrdersPresentationFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrdersPresentation/OrdersPresentationQueue.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/OrdersFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersContainerPlan+Presentation.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersContainerPlan+Requests.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersContainerPlan+Writes.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersEditorOptions.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersMergeFlowOperations.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersWriteOutcome.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Requests/OrdersRootRequest.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Views/OrdersCompactView.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Views/OrdersRegularListContent.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Views/OrdersView.swift
  - apps/ios/BuyLedger/Resources/Localizable.xcstrings
  - apps/ios/BuyLedgerAccessibilityIDs/BLAccessibilityID+More.swift
  - apps/ios/BuyLedgerAccessibilityIDs/BLAccessibilityID+Orders.swift
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestConfigurationInvalidValuesTests.swift
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestSeedCategoryFilterTests.swift
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestSeedDataCategoryFilterTests.swift
  - apps/ios/BuyLedgerTests/App/Testing/BLUITestSeedDataTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/FeeBaseAmountsTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/LedgerOrderFeeBaseAmountsTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/LedgerOrderFeeItemRenamingTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/LedgerOrderMergeTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/LedgerOrderRebuildTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/LookupNameOrderingTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderFeeEntryAmountTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderFeeEntryCombinationTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderFeeEntryResolverTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderMergeTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderSourceInfoFeeItemReferencesTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderSourceInfoMergingTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderSourceInfoPaymentMethodReferencesTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillMigrationTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillRecordsTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillTestSupport.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/FeeBackfillTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/PersistedValueShapeTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/SchemaMigrationTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/SchemaShapeGuardTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureCampaignLoadingTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureCampaignsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureCascadeTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureDefaultCurrencyTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureFeeItemManagementTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureFeeItemOrdersTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureFeeItemTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLoadRequestsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogAdditionsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogRequestsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupRenameTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupSyncTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureNewOrderOptionsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeaturePaymentMethodCorrectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignEditFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignFeaturePresentationTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignFeatureReminderCancellationTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignIntegrationDeleteTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignIntegrationRenameTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignPresentationQueueTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/FeeItemEditFormFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/FeeItemManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/FeeItemReferencesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/FeeItemRejectionMessageTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/FeeItemRulesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupCatalogFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupCatalogTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeatureAlertTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeatureFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeatureFormsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceCatalogResultTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceFeeItemCascadeTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceFeeItemsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceOrderSourceCascadeTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceOrderSourceConfigurationTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServicePaymentMethodAtomicityTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServicePaymentMethodEditsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServicePaymentMethodSelectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceRenameNoOpsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceRenamesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceConfigurationRulesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceEditFormFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceInfoFeeItemReferencesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceInfoMergingTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceInfoPaymentMethodReferencesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureAlertTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureFormsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceMergingTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodCorrectionFeatureConfirmationTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureAlertTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureCorrectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureStoredOrdersTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodReferencesTests.swift
  - apps/ios/BuyLedgerTests/Features/More/MoreFeatureFeeItemRelayTests.swift
  - apps/ios/BuyLedgerTests/Features/More/MoreFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderCategoryPickerFeatureDismissalTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderCategoryPickerFeatureSelectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderCategoryPickerFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderCategoryPickerFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderDraftCustomerTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderDraftTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderEditCampaignOptionsTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderEditFeatureDiscardTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderEditFeaturePaymentMethodTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderEditFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderFilterFeatureClearTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderFilterFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderListFeatureCategoryPickerApplyTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderListFeatureFilterSheetTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderMergeFeatureCandidateSelectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderServiceDecodingTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderServiceFeeEntriesTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderServiceMergeFailureMappingTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderServiceMergeTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderServicePropertiesToFetchTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderWritesFeatureMergeTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderWritesFeatureRequestsTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderWritesFeatureStoredOrdersTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersCascadeOperationsStoredOrdersTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersContainerPlanPresentationTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersContainerPlanWritesTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureAISummaryProjectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureCreateTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureDeleteEditFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureEditFieldsTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureFailureTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureFormPrefillTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureMergeSaveTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureMergeTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureMergeWritesTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureOptionWriteFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureSaveFailureTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureStatusFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureStatusWritesTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFilterOperationsFilterSheetTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersPresentationFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersPresentationFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersPresentationFeatureTransitionTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersViewLayoutTests.swift
  - apps/ios/BuyLedgerTests/Fixtures/FeeItemInfo+Fixture.swift
  - apps/ios/BuyLedgerTests/Fixtures/LedgerOrder+Fixture.swift
  - apps/ios/BuyLedgerTests/Fixtures/OrderSourceInfo+Fixture.swift
  - apps/ios/BuyLedgerTests/Guards/ActionGrouping/ActionGroupingScanTests.swift
  - apps/ios/BuyLedgerTests/Guards/ActionGrouping/ActionGroupingScanner.swift
  - apps/ios/BuyLedgerTests/Guards/OrderListSnapshotSourceScanTests.swift
  - apps/ios/BuyLedgerTests/Guards/OrderServicePropertiesToFetchTests.swift
  - apps/ios/BuyLedgerTests/Guards/ProjectionWriteBoundary/ProjectionWriteBoundaryGuardsTests.swift
  - apps/ios/BuyLedgerTests/Guards/ServiceOwnership/ServiceOwnershipScanDatabaseCasesTests.swift
  - apps/ios/BuyLedgerTests/Guards/ServiceOwnership/ServiceOwnershipScanReferenceCasesTests.swift
  - apps/ios/BuyLedgerTests/Guards/ServiceOwnership/ServiceOwnershipScanTests.swift
  - apps/ios/BuyLedgerTests/Guards/ToolReadableWidthGuardTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotLookupsTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotLookupsTests/feeItemManagementEmptyBaseline.1.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotMoreTests/moreView_預設清單_顯示各入口.1.png
  - apps/ios/BuyLedgerTests/Support/CampaignFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Support/Decimal+TestLiteral.swift
  - apps/ios/BuyLedgerTests/Support/OrderServiceResidueTestSupport.swift
  - apps/ios/BuyLedgerTests/Support/OrdersFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Support/ResidueProbeModels.swift
  - apps/ios/BuyLedgerTests/Support/RootFeatureTestSupport.swift
  - apps/ios/BuyLedgerUITests/Screens/App/RootNavigationScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Campaigns/CampaignsScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Customers/CustomersScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Dashboard/DashboardScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Insights/InsightsScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/More/FeeItemEditScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/More/LookupManagementScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/More/OrderSourceEditScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/More/SettingsScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Orders/OrderDetailScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Orders/OrdersScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Tools/FxScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Tools/QuoteScreen.swift
  - apps/ios/BuyLedgerUITests/Support/LaunchOptions.swift
  - apps/ios/BuyLedgerUITests/Support/MoreDestinationIdentifiers.swift
  - apps/ios/BuyLedgerUITests/Support/XCTestCase+PlatformScope.swift
  - apps/ios/BuyLedgerUITests/Support/XCUIApplication+PickerInteraction.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignDetailUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignEditDateRowUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignEditUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignsProgressAccessibilityUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignsUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Customers/CustomersLoadStateUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Customers/CustomersUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Customers/RootNavigationCustomerOrdersUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Dashboard/DashboardLayoutUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/CampaignEditInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/FxInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/LookupManagementInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/MergeFlowInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/OptionPickerInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/OrderEditInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/OrdersSearchInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/QuoteInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Forms/SettingsInputFocusUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Insights/InsightsLaunchLoadingUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Insights/InsightsLayoutUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Insights/InsightsUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/More/FeeItemEditUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/More/LookupManagementUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/More/OrderEditRenamedCategoryUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/More/OrderSourceEditUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/CampaignsAdaptiveLayoutUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/DashboardAdaptiveLayoutUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/OrderEditDraftRotationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/OrdersAdaptiveLayoutUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/OrdersSelectionUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/RootNavigationContinuityUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/RootNavigationLoadFailureUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/RootNavigationReadableWidthUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/RootNavigationScenarioUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Navigation/SettingsLanguageUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Detail/AISummaryUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Detail/MergeFlowUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Detail/OrderDetailMoreMenuUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Detail/OrderDetailUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Detail/PhotoViewerUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Edit/OrderEditAddOptionUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Edit/OrderEditCreateUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Edit/OrderEditDateRowUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Edit/OrderEditDirtyUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Edit/OrderEditKeyboardDismissUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Filters/OrderCategoryPickerLargeUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Filters/OrderCategoryPickerUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Filters/OrderFilterSheetLargeUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Filters/OrderFilterSheetUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Filters/OrdersPaymentMethodMenuUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderEditRotationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrdersLoadFailureUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrdersNavigationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrdersUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Regular/OrdersRegularAccessibilitySizeUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Regular/OrdersRegularClearFiltersUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Regular/OrdersRegularColumnScopeUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Regular/OrdersRegularColumnWidthUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/Regular/OrdersRegularSearchBarUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/BLUITestConfigurationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/DashboardOrientationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/InsightsOrientationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/OrdersOrientationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/RootNavigationOrientationUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/FxUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/OptionPickerCurrencyUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/QuoteUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/RootNavigationToolLoadUITests.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/SettingsGoalInputUITests.swift
  - apps/ios/CLAUDE.md
  - apps/ios/README.md
-->

---
### Requirement: Rates saved from the lookup editors keep two percentage decimals

When the fee item editor or the order source editor saves a rate, the entered percentage SHALL be rounded to two decimal places with halves rounded away from zero before it is divided by 100. This is the same rounding that a rate entered on an order receives, so that the rate shown in the editor is the rate used in the calculation. Whether a rate is within the allowed range SHALL be judged on the rounded rate. A rate that was stored earlier with more decimal places SHALL stay unchanged when the user saves the editor without changing that rate, and SHALL NOT count as an unsaved change. Selecting another payment method for an accepted payment method SHALL NOT count as changing the rates under it. A fixed amount SHALL be saved as entered.

#### Scenario: A rate with three percentage decimals

- **WHEN** the user enters the rate 3.666 percent for a fee item, for an order source's own fee, or for a fee under an accepted payment method, and saves
- **THEN** the stored rate is 0.0367

#### Scenario: Changing the calculation of an entered value to a rate

- **GIVEN** the user adds a fee item and enters 3.666 while the calculation is a fixed amount
- **WHEN** the user changes the calculation to a rate and saves
- **THEN** the stored rate is 0.0367

#### Scenario: A rate stored earlier is not rewritten

- **GIVEN** a stored rate of 0.03666
- **WHEN** the user opens the editor, changes only the name and saves
- **THEN** the stored rate is still 0.03666, and the editor had no unsaved change before the name was changed

#### Scenario: Changing the payment method keeps the rates under it

- **GIVEN** an order source accepts a payment method whose fee has a stored rate of 0.03666
- **WHEN** the user selects another payment method for that entry, leaves the rate as it is and saves
- **THEN** the fee under the newly selected payment method is stored with the rate 0.03666

#### Scenario: A rate that rounds into the allowed range

- **WHEN** the user enters the rate 100.004 percent and saves
- **THEN** the rate is accepted and stored as 1

#### Scenario: A fixed amount keeps its decimals

- **WHEN** the user enters the fixed amount 30.555 and saves
- **THEN** the stored amount is 30.555

<!-- @trace
source: 01-kmp-migration-baseline
updated: 2026-12-23
code:
  - CLAUDE.md
  - README.md
  - apps/ios/BuyLedger/Core/Domain/CampaignSummary.swift
  - apps/ios/BuyLedger/Core/Domain/CustomerTier.swift
  - apps/ios/BuyLedger/Core/Domain/FeeRounding.swift
  - apps/ios/BuyLedger/Core/Domain/FxRateSnapshot.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrder.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerReadOrder.swift
  - apps/ios/BuyLedger/Core/Domain/LookupNameOrdering.swift
  - apps/ios/BuyLedger/Core/Domain/OrderFeeEntry.swift
  - apps/ios/BuyLedger/Core/Domain/OrderSummary.swift
  - apps/ios/BuyLedger/Core/Extensions/Decimal+Extensions.swift
  - apps/ios/BuyLedger/Core/Networking/ExchangeRate/ExchangeRateLatestResponse.swift
  - apps/ios/BuyLedger/Features/Campaigns/Data/CampaignService.swift
  - apps/ios/BuyLedger/Features/Campaigns/Presentation/CampaignWrites/CampaignWritesFeature.swift
  - apps/ios/BuyLedger/Features/Customers/Presentation/Root/CustomerRow.swift
  - apps/ios/BuyLedger/Features/Dashboard/Domain/DashboardStats.swift
  - apps/ios/BuyLedger/Features/Dashboard/Presentation/Formatting/GoalProgressFormatStyle.swift
  - apps/ios/BuyLedger/Features/Dashboard/Presentation/Root/Views/DashboardHeroCard.swift
  - apps/ios/BuyLedger/Features/FX/Presentation/Root/FxFeature.swift
  - apps/ios/BuyLedger/Features/Insights/Domain/CampaignProfitRank.swift
  - apps/ios/BuyLedger/Features/Insights/Domain/InsightsStats.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/FeeItemEditForm/FeeItemEditFormFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/AcceptedPaymentMethodDraft.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceEditForm/OrderSourceEditFormFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Data/OrderService.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Queries/OrderDateSection.swift
  - apps/ios/BuyLedger/Features/Quote/Presentation/QuoteRate/QuoteRateFeature.swift
  - apps/ios/BuyLedger/Features/Quote/Presentation/Root/QuoteFeature.swift
  - apps/ios/BuyLedgerTests/Core/Currency/ExchangeRateServiceTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/CampaignSummaryTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/FxRateSnapshotTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/LedgerOrderMergeTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderCalculationTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderFeeEntryAmountTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/SchemaMigrationTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignServiceTests.swift
  - apps/ios/BuyLedgerTests/Features/Campaigns/CampaignWritesFeatureSaveTests.swift
  - apps/ios/BuyLedgerTests/Features/Customers/CustomerRowTests.swift
  - apps/ios/BuyLedgerTests/Features/Customers/CustomersFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Dashboard/DashboardStatsComparisonTests.swift
  - apps/ios/BuyLedgerTests/Features/Dashboard/DashboardStatsProgressTests.swift
  - apps/ios/BuyLedgerTests/Features/Dashboard/GoalProgressFormatStyleTests.swift
  - apps/ios/BuyLedgerTests/Features/FX/FxFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Insights/InsightsStatsBreakdownTests.swift
  - apps/ios/BuyLedgerTests/Features/Insights/InsightsStatsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/FeeItemEditFormFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceEditFormFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderDateSectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderServiceReadsTests.swift
  - apps/ios/BuyLedgerTests/Features/Quote/QuoteFeaturePricingTests.swift
  - apps/ios/BuyLedgerTests/Guards/LegacyStoreAuditScriptTests.swift
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimal.swift
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalError.swift
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Parity/EpochMilliseconds.swift
  - apps/ios/BuyLedgerTests/Parity/EpochMillisecondsTests.swift
  - apps/ios/BuyLedgerTests/Parity/ExplicitNull.swift
  - apps/ios/BuyLedgerTests/Parity/ParityCampaign.swift
  - apps/ios/BuyLedgerTests/Parity/ParityCase.swift
  - apps/ios/BuyLedgerTests/Parity/ParityDatedInput.swift
  - apps/ios/BuyLedgerTests/Parity/ParityDatedInputProtocol.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFeeEntry.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixture.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureError.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityJSON.swift
  - apps/ios/BuyLedgerTests/Parity/ParityJSONTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityOrder.swift
  - apps/ios/BuyLedgerTests/Parity/ParityOrderTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParitySubject.swift
  - apps/ios/BuyLedgerTests/Parity/ParitySubjectProtocol.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/CampaignAutoCloseParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/CampaignSummaryParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/CustomerRowsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/DashboardStatsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/DecimalArithmeticParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/FeeEntryResolutionParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/InsightsStatsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/OrderSummaryParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/QuotePricingParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/RevenueAttributionParity.swift
  - apps/ios/BuyLedgerUITests/Tests/More/FeeItemEditUITests.swift
  - apps/ios/CLAUDE.md
  - apps/ios/README.md
  - apps/ios/scripts/legacy-store-audit.sh
  - apps/ios/scripts/upload-testflight.sh
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/campaign-auto-close.json
  - shared/fixtures/parity/campaign-summary.json
  - shared/fixtures/parity/customer-rows.json
  - shared/fixtures/parity/dashboard-stats.json
  - shared/fixtures/parity/decimal-arithmetic.json
  - shared/fixtures/parity/fee-entry-resolution.json
  - shared/fixtures/parity/insights-stats.json
  - shared/fixtures/parity/order-summary.json
  - shared/fixtures/parity/quote-pricing.json
  - shared/fixtures/parity/revenue-attribution.json
-->
