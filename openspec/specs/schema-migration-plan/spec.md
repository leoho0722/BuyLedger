# schema-migration-plan Specification

## Purpose

TBD - created by archiving change 'prune-legacy-schema-versions'. Update Purpose after archive.

## Requirements

### Requirement: Contiguous migration chain from floor to target

The migration plan SHALL declare its versioned schemas as a contiguous, totally-ordered chain from the lowest supported store version (the floor) up to and including the current target schema, and SHALL provide exactly one migration stage bridging each adjacent version pair. The ModelContainer SHALL be constructed against the target schema together with this migration plan.

#### Scenario: Store at the floor version migrates to the target

- **WHEN** an on-disk store persisted at the floor schema version is opened with the migration plan
- **THEN** the bridging stage runs and the store is migrated to the target version

#### Scenario: Store already at the target opens without migration

- **WHEN** an on-disk store already at the target schema version is opened
- **THEN** no migration stage runs and the store opens unchanged


<!-- @trace
source: prune-legacy-schema-versions
updated: 2026-05-30
code:
  - apps/apple/BuyLedger/Core/Persistence/BuyLedgerSchema.swift
  - apps/apple/BuyLedgerTests/SchemaMigrationTests.swift
  - CLAUDE.md
-->

---
### Requirement: Data preservation across retained migrations

Opening a store at any retained version SHALL preserve every persisted record and its field values through migration to the target. No retained migration stage SHALL drop or corrupt existing rows. When a persisted field or master-data entity is renamed, the bridging migration SHALL preserve existing values under the new name rather than dropping them. When a field is replaced by a new representation, the bridging migration SHALL carry its values into that representation, and a later stage SHALL remove the replaced field only after every reader uses the new one; a field SHALL be discarded without being carried only when the requirement introducing that change states why its values no longer have any effect. When an attribute's storage location changes — for example when binary payloads move out of the record row into adjacent external storage — the bridging migration SHALL preserve the stored values byte for byte, and SHALL NOT require existing rows to be rewritten in order to remain readable.

The stage kind bridging a version pair SHALL be chosen on the evidence of an on-disk migration test rather than assumed from the shape of the change.

#### Scenario: Orders survive floor-to-target migration

- **WHEN** a store written at the floor version contains order records and their related master data
- **THEN** after opening with the plan, all order records and their fields remain intact at the target version

##### Example: an order and its master data survive V15 to V18 migration

- **GIVEN** an on-disk store at the floor version (V15) containing 1 order record with a customer, two categories, two campaign names, two merged source IDs, the reconciliation status "對帳成功" and one photo, plus the order sources "蝦皮" and "IG" and the payment methods "無卡" (cardless), "匯款" (bank transfer) and "信用卡" (no flags)
- **WHEN** the store is reopened with the migration plan targeting V18
- **THEN** the order is present with the same customer, categories, campaign names, merged source IDs, reconciliation status and photo bytes, both order sources remain, and each payment method keeps its flags

#### Scenario: Reconciliation-status rename migration preserves values

- **WHEN** a store persisted before the reconciliation-status rename (the order field and master table previously named with the "verification" identifier) is opened with the migration plan
- **THEN** every order's reconciliation-status value and every reconciliation-status master entry is preserved under the renamed field and table, with no rows dropped

#### Scenario: Relocating binary payloads preserves them byte for byte

- **WHEN** a store persisted before an attribute's binary payloads moved to external storage is opened with the plan targeting the version that relocates them
- **THEN** every record retains its payloads with identical bytes, and records written before the change remain readable without being rewritten

#### Scenario: Stage kind is settled by test evidence

- **WHEN** a new version pair is bridged and it is unclear whether a lightweight stage suffices
- **THEN** an on-disk migration test decides it, and a custom stage is adopted only after a lightweight stage is observed to fail, or when the stage must backfill data derived from existing rows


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
### Requirement: Removing pre-floor schema versions is a one-way operation

Removing the oldest versioned schemas and their stages SHALL raise the floor to the lowest retained version. After removal, a store persisted at a version below the new floor SHALL have no migration path, and ModelContainer initialization SHALL fail for such a store. Schema-version removal SHALL only be performed when no installed store can be at or below the removed versions. A store that cannot be migrated SHALL be preserved in place rather than reset, so that a later release which restores the missing migration path can still open it.

#### Scenario: Store below the floor has no migration path

- **WHEN** an on-disk store at a version below the floor is opened with the collapsed plan
- **THEN** ModelContainer initialization throws because no migration path exists

#### Scenario: Persistence fallback preserves an unmigratable store

- **WHEN** ModelContainer initialization throws because the store predates the floor
- **THEN** the app-level persistence bootstrap leaves every store file untouched, falls back to an in-memory container, and reports a degraded launch outcome that the app surfaces to the user

#### Scenario: A later release can still open the preserved store

- **WHEN** a subsequent release restores a migration path that covers the preserved store version
- **THEN** the preserved store opens and migrates normally, because it was never reset


<!-- @trace
source: persistence-failure-safe-recovery
updated: 2026-08-15
code:
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Chips/BLFilterChip.swift
  - apps/ios/BuyLedgerTests/PaymentMethodPersistenceTests.swift
  - apps/ios/BuyLedger/Features/FX/ExchangeRateClient.swift
  - apps/ios/BuyLedgerTests/OrderMergeFeatureTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrderMergeFeature.swift
  - apps/ios/BuyLedger/Features/Orders/OrderDetailPath.swift
  - apps/ios/BuyLedger/Core/Persistence/OrderRecord.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupManagementFeature.swift
  - apps/ios/BuyLedger/Features/Dashboard/DashboardView.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Cards/BLCard.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestSeedData.swift
  - apps/ios/BuyLedger/Features/App/PersistenceFailureView.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/States/BLLoadFailureView.swift
  - apps/ios/BuyLedger/Core/Testing/BLUITestHarness.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/PaymentReceiptStatus.generated.swift
  - apps/ios/BuyLedgerUITests/Screens/CampaignsScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/Screen.swift
  - apps/ios/BuyLedgerUITests/Support/AppNavigator.swift
  - apps/ios/BuyLedger/Core/Testing/BLUITestConfiguration.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/LedgerCustomer.generated.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupCatalog.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersFeature+StateQuery.swift
  - apps/ios/BuyLedgerTests/PhotoDataProcessorTests.swift
  - apps/ios/BuyLedger/Resources/PrivacyInfo.xcprivacy
  - apps/ios/BuyLedgerTests/HTTPClientTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/TelemetryClient.swift
  - apps/ios/BuyLedgerUITests/Support/MenuInteraction.swift
  - shared/data-model/fixtures/expected/typescript/SamplePreference.ts
  - apps/ios/BuyLedgerTests/CampaignSummaryTests.swift
  - apps/ios/BuyLedger/Core/Networking/AppConfiguration.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignSummary.swift
  - apps/ios/BuyLedgerUITests/Screens/SettingsScreen.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLPalette.swift
  - apps/ios/BuyLedger/Features/FX/FxFeature.swift
  - shared/data-model/fixtures/expected/typescript/SampleProfile.ts
  - apps/ios/BuyLedger/Features/Campaigns/CampaignEditFeature.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignFeature.swift
  - apps/ios/BuyLedgerTests/APIErrorMappingTests.swift
  - apps/ios/BuyLedgerUITests/PhotoViewerPagingTests.swift
  - shared/data-model/schema/Money.yaml
  - shared/data-model/README.md
  - apps/ios/BuyLedgerUITests/Screens/QuoteScreen.swift
  - apps/ios/BuyLedgerTests/OrderCalculationTests.swift
  - apps/ios/CLAUDE.md
  - apps/ios/BuyLedger/Core/Persistence/CampaignReminderPersistence.swift
  - apps/ios/BuyLedger.xcodeproj/xcshareddata/xcschemes/BuyLedger.xcscheme
  - apps/ios/BuyLedgerTests/CustomersFeatureTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/CalendarReminderClient.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrder+Samples.swift
  - apps/ios/BuyLedger/Features/AISummary/OllamaClient.swift
  - apps/ios/BuyLedgerTests/BLAccessibilityIDTests.swift
  - AGENTS.md
  - apps/ios/BuyLedger/Core/Persistence/OrderSourceRecord.swift
  - apps/ios/BuyLedgerUITests/Support/SheetInteraction.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/AISummaryTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/NameLookupOperations.swift
  - apps/ios/BuyLedger/Features/App/RootFeature.swift
  - apps/ios/BuyLedger/Features/Orders/OrderStatusFilter.swift
  - apps/ios/BuyLedger/Features/AISummary/AISummaryView.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderFilterSheet.swift
  - apps/ios/BuyLedgerUITests/Screens/AppLockScreen.swift
  - apps/ios/BuyLedgerTests/AccessibilityConventionScanTests.swift
  - apps/ios/BuyLedgerTests/InsightsStatsTests.swift
  - shared/data-model/schema/CustomerTier.yaml
  - apps/ios/BuyLedger/Features/Orders/Components/OrderRowView.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/QuoteTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrderDraft.swift
  - apps/ios/BuyLedgerUITests/Tests/Customers/CustomersTests.swift
  - shared/data-model/fixtures/expected/kotlin/SamplePreference.kt
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Tags/BLTagPill.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsView.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/persistenceFailureViewBaseline.1.png
  - apps/ios/BuyLedger/Core/Networking/ExchangeRateDTO.swift
  - apps/ios/BuyLedger/Core/Domain/OrderSummary.swift
  - apps/ios/BuyLedgerUITests/Screens/MergeFlowScreen.swift
  - apps/ios/BuyLedger/App/AppLaunchConfigurator.swift
  - apps/ios/BuyLedger/Core/Networking/ExchangeRateClient.swift
  - apps/ios/BuyLedger/Features/Quote/QuoteFeature.swift
  - apps/ios/BuyLedger/Core/Networking/HTTPMethod.swift
  - apps/ios/BuyLedger/Core/Persistence/PaymentMethodRecord.swift
  - apps/ios/BuyLedgerTests/SnapshotTests.swift
  - apps/ios/BuyLedgerUITests/Support/LaunchOptions.swift
  - apps/ios/BuyLedger/Core/Dependencies/CampaignRepository.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLFormatters.swift
  - apps/ios/BuyLedgerTests/BLUITestConfigurationTests.swift
  - apps/ios/BuyLedgerTests/BLFormattersTests.swift
  - apps/ios/BuyLedger/Shared/Localization/AppLanguage.swift
  - apps/ios/BuyLedgerAccessibilityIDs/BLAccessibilityID.swift
  - shared/data-model/fixtures/expected/kotlin/SampleReceipt.kt
  - apps/ios/BuyLedger/Features/Lookups/LookupKind.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLTone.swift
  - shared/data-model/fixtures/expected/kotlin/SampleSequence.kt
  - apps/ios/BuyLedger/Core/Dependencies/PaymentMethodRepository.swift
  - apps/ios/BuyLedgerTests/CampaignIntegrationTests.swift
  - apps/ios/BuyLedger/Core/Persistence/ReconciliationStatusRecord.swift
  - apps/ios/BuyLedger/Features/Dashboard/DashboardStats.swift
  - apps/ios/BuyLedgerTests/AppScenePhaseCoordinatorTests.swift
  - apps/ios/BuyLedger/Core/Networking/APIError.swift
  - apps/ios/BuyLedgerTests/PersistenceErrorContractTests.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrderItem.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/HarnessSelfCheckTests.swift
  - apps/ios/BuyLedgerTests/PrivacyManifestTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Images/BLPhotoViewer.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/ViewModifiers/BLCardShadow.swift
  - shared/data-model/schema/PaymentMethodInfo.yaml
  - apps/ios/BuyLedger/Features/Orders/Components/OptionPickerSheet.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/Campaign.generated.swift
  - apps/ios/BuyLedger/Core/Domain/FxRates.swift
  - shared/data-model/fixtures/expected/swift/SampleSequence.generated.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/ViewModifiers/BLTypographyModifier.swift
  - apps/ios/BuyLedgerTests/OrdersBatchOperationsTests.swift
  - apps/ios/BuyLedgerUITests/Screens/AISummaryScreen.swift
  - apps/ios/BuyLedger/Core/Dependencies/CategoryRepository.swift
  - apps/ios/BuyLedgerUITests/Screens/InsightsScreen.swift
  - apps/ios/BuyLedger/Features/FX/ExchangeRateDTO.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewBaseline.1.png
  - apps/ios/BuyLedger/Core/Persistence/BuyLedgerSchema.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Pickers/OptionPickerSheet.swift
  - apps/ios/BuyLedger/Core/Persistence/PersistenceContainer.swift
  - apps/ios/BuyLedger/Features/Insights/InsightsFeature.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Progress/BLProgressBar.swift
  - apps/ios/BuyLedger/Core/Persistence/CategoryRecord.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteViewRateUnavailable.1.png
  - shared/data-model/fixtures/expected/swift/SampleReceipt.generated.swift
  - apps/ios/BuyLedger/Features/Orders/OrderDatePeriod.swift
  - apps/ios/BuyLedger/Features/Insights/InsightsStats.swift
  - apps/ios/BuyLedger/Core/Domain/Campaign.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderEditDirtyTests.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/CampaignStatus.generated.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestSeedProfile.swift
  - apps/ios/BuyLedger/Core/Domain/OrderMerge.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Buttons/BLButtonStyle.swift
  - apps/ios/BuyLedgerTests/OrderPersistenceTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteViewBaseline.1.png
  - apps/ios/BuyLedgerTests/NameLookupPersistenceTests.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrdersToolbarContent.swift
  - apps/ios/BuyLedger/Features/Insights/InsightsView.swift
  - shared/data-model/fixtures/schema/sample-enums.yaml
  - apps/ios/BuyLedgerUITests/Tests/Smoke/LaunchSmokeTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Forms/PaymentMethodEditorSheet.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLBarChart.swift
  - apps/ios/BuyLedger/Core/Persistence/OrderSourcePersistence.swift
  - apps/ios/BuyLedger/Core/Dependencies/ReconciliationStatusRepository.swift
  - shared/data-model/fixtures/expected/typescript/SampleQuote.ts
  - apps/ios/BuyLedgerTests/OrderEditFeatureTests.swift
  - apps/ios/BuyLedgerTests/NumericInputGroupingScanTests.swift
  - apps/ios/BuyLedgerUITests/Support/Waiting.swift
  - apps/ios/BuyLedger/Resources/InfoPlist.xcstrings
  - shared/data-model/fixtures/expected/swift/SampleStatus.generated.swift
  - apps/ios/BuyLedger/Core/Sync/SyncQueueItem.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderDetailTests.swift
  - shared/data-model/generator/src/datamodel-gen.ts
  - apps/ios/BuyLedger/Features/Quote/QuoteView.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderSourceRepository.swift
  - apps/ios/BuyLedger/Core/Persistence/NameLookupPersistence.swift
  - apps/ios/BuyLedgerTests/BLPhotoViewerTests.swift
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests.swift
  - shared/data-model/fixtures/expected/typescript/SampleSequence.ts
  - apps/ios/BuyLedgerTests/CampaignEditFeatureTests.swift
  - apps/ios/BuyLedgerTests/LocalizationCatalogTests.swift
  - apps/ios/BuyLedger/Features/App/RootSidebarLayout.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrder.swift
  - apps/ios/BuyLedger.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved
  - apps/ios/BuyLedger/Core/Dependencies/PhotoClient.swift
  - apps/ios/BuyLedger/Core/Dependencies/CurrencyMetadataRepository.swift
  - apps/ios/BuyLedger/Core/Networking/HTTPClient.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupManagementView.swift
  - apps/ios/BuyLedgerTests/ContrastComplianceTests.swift
  - apps/ios/BuyLedgerTests/InsightsFeatureTests.swift
  - apps/ios/BuyLedger.xctestplan
  - apps/ios/BuyLedgerUITests/Support/ValueParsing.swift
  - shared/data-model/schema/LedgerOrderItem.yaml
  - apps/ios/BuyLedgerUITests/Support/TextInput.swift
  - apps/ios/BuyLedger/Features/App/SidebarBadgeCounts.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupManagementDestination.swift
  - shared/data-model/fixtures/expected/kotlin/SampleStatus.kt
  - apps/ios/BuyLedgerTests/CalendarReminderTests.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/FxRateSnapshot.generated.swift
  - apps/ios/BuyLedgerUITests/Tests/Insights/InsightsTests.swift
  - apps/ios/BuyLedgerTests/ColorContrast.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/Money.generated.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignDetailView.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Images/BLPhotoThumbnail.swift
  - apps/ios/BuyLedger/Features/Customers/CustomersView.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/AppLockTests.swift
  - apps/ios/BuyLedgerUITests/Screens/DashboardScreen.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/LedgerOrder.generated.swift
  - apps/ios/BuyLedger/Features/FX/FxView.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLMetrics.swift
  - shared/data-model/fixtures/expected/kotlin/SampleQuote.kt
  - apps/ios/BuyLedger/Features/App/AppLockFeature.swift
  - apps/ios/BuyLedgerTests/AppConfigurationTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersCompactView.swift
  - apps/ios/BuyLedgerTests/QuoteFeatureTests.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsStorage.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignListView.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewLongContentBaseline.1.png
  - apps/ios/BuyLedgerTests/LookupCatalogTests.swift
  - shared/data-model/schema/OrderStatus.yaml
  - shared/data-model/fixtures/schema/sample-trait-matrix.yaml
  - apps/ios/BuyLedger/Core/Persistence/CampaignReminderRecord.swift
  - apps/ios/BuyLedger/Core/Sync/SyncMeta.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderFormatters.swift
  - apps/ios/BuyLedgerTests/SchemaMigrationTests.swift
  - apps/ios/BuyLedgerUITests/Screens/OrderDetailScreen.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersMergeFlowOperations.swift
  - .github/workflows/ci.yml
  - apps/ios/BuyLedger/Features/Orders/Components/OrderMergeCandidateSheet.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/States/BLDelayedProgressView.swift
  - apps/ios/BuyLedger/Features/More/MoreView.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderSelectableRow.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/PaymentMethodInfo.generated.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/ViewModifiers/BLHeroCardBackground.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersFeature.swift
  - apps/ios/BuyLedger/Resources/GoogleService-Info.example.plist
  - shared/data-model/fixtures/expected/swift/SampleGrade.generated.swift
  - apps/ios/BuyLedgerTests/CampaignPersistenceTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersBatchOperations.swift
  - apps/ios/BuyLedger/App/AppDelegate.swift
  - shared/data-model/schema/FxRateSnapshot.yaml
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewBaseline.1.png
  - apps/ios/BuyLedger/Features/FX/FxRates.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLDonutChart.swift
  - apps/ios/BuyLedger/Core/Domain/Campaign+Samples.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Avatar/BLAvatar.swift
  - apps/ios/BuyLedgerTests/CurrencyMetadataCacheTests.swift
  - apps/ios/BuyLedgerTests/OrdersSearchCancellationTests.swift
  - apps/ios/BuyLedger/Core/Persistence/PersistenceError.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestHarness.swift
  - shared/data-model/schema/LedgerCustomer.yaml
  - apps/ios/BuyLedgerTests/CampaignFeatureTests.swift
  - apps/ios/BuyLedger/Core/Networking/URLRequestBuilder.swift
  - apps/ios/BuyLedgerUITests/Screens/OptionPickerScreen.swift
  - apps/ios/BuyLedgerTests/ExchangeRateClientTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/OpenSettingsClient.swift
  - apps/ios/README.md
  - apps/ios/BuyLedger/Core/Domain/FxRateSnapshot.swift
  - shared/data-model/fixtures/schema/sample-orders.yaml
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLSparkline.swift
  - apps/ios/BuyLedgerTests/ColorContrastTests.swift
  - apps/ios/BuyLedger/Features/Orders/LedgerOrder+OrderMutation.swift
  - shared/data-model/fixtures/expected/typescript/SampleStatus.ts
  - apps/ios/BuyLedgerUITests/Screens/OrdersScreen.swift
  - apps/ios/BuyLedgerUITests-Performance.xctestplan
  - apps/ios/BuyLedgerTests/OrderStatusTests.swift
  - apps/ios/BuyLedger.xcodeproj/project.pbxproj
  - shared/data-model/fixtures/expected/typescript/SampleGrade.ts
  - shared/data-model/schema/PaymentReceiptStatus.yaml
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLBarChartValue.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderMergeTests.swift
  - apps/ios/BuyLedger/Core/Persistence/OrderPersistence.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLStatusHue.swift
  - apps/ios/BuyLedgerTests/BiometricAuthClientTests.swift
  - apps/ios/BuyLedgerTests/ProjectionWriteBoundaryTests.swift
  - shared/data-model/fixtures/expected/kotlin/SampleGrade.kt
  - apps/ios/BuyLedger/Features/Orders/OrdersFilterOperations.swift
  - shared/data-model/fixtures/expected/swift/SampleQuote.generated.swift
  - shared/data-model/schema/Campaign.yaml
  - apps/ios/BuyLedger/Core/Persistence/PersistenceStoreQuarantineClient.swift
  - apps/ios/BuyLedgerUITests/KeyboardDismissTests.swift
  - apps/ios/BuyLedger/Features/Dashboard/DashboardFeature.swift
  - apps/ios/BuyLedger/Shared/Media/PhotoDataProcessor.swift
  - apps/ios/BuyLedger/Core/Testing/BLUITestDependencyOverrides.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignFormatters.swift
  - apps/ios/BuyLedgerTests/TestDependencies.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/CustomerTier.generated.swift
  - apps/ios/BuyLedger/Core/Dependencies/BiometricAuthClient.swift
  - apps/ios/BuyLedgerTests/OrdersLoadStateTests.swift
  - apps/ios/BuyLedger/Features/Customers/CustomersFeature.swift
  - apps/ios/BuyLedgerUITests/Screens/FxScreen.swift
  - apps/ios/BuyLedger/Core/Persistence/CampaignPersistence.swift
  - apps/ios/BuyLedgerUITests/Screens/OrderEditScreen.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrdersListTests.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/OrderStatus.generated.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignListTests.swift
  - shared/data-model/fixtures/expected/swift/SamplePreference.generated.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestDependencyOverrides.swift
  - apps/ios/BuyLedgerTests/OrderEditFocusTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Status/BLStatusPill.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersView.swift
  - apps/ios/BuyLedger/Shared/Extensions/Image+Extensions.swift
  - apps/ios/BuyLedgerUITests/Support/Assertions.swift
  - shared/data-model/fixtures/expected/typescript/SampleReceipt.ts
  - apps/ios/BuyLedger/Features/Orders/OrderEditFeature.swift
  - apps/ios/BuyLedger/Core/Dependencies/CampaignReminderRepository.swift
  - apps/ios/BuyLedgerUITests/Support/BLUITestCase.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestConfiguration.swift
  - apps/ios/BuyLedger/Core/Persistence/CategoryPersistence.swift
  - apps/ios/BuyLedger/Features/App/PersistenceFailureFeature.swift
  - apps/ios/BuyLedger/Features/AISummary/OllamaDTO.swift
  - apps/ios/BuyLedger/App/BuyLedgerApp.swift
  - apps/ios/BuyLedgerTests/OllamaClientTests.swift
  - apps/ios/BuyLedgerTests/TestSuiteIntegrityTests.swift
  - shared/data-model/fixtures/expected/kotlin/SampleProfile.kt
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Badges/BLBadge.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderRepository.swift
  - apps/ios/BuyLedger/Features/App/RootTabLayout.swift
  - apps/ios/BuyLedgerTests/PersistenceFailureFeatureTests.swift
  - apps/ios/BuyLedger/Features/Orders/Components/PaymentMethodEditorSheet.swift
  - apps/ios/BuyLedgerTests/InsightsAttributionTests.swift
  - apps/ios/BuyLedger/Features/App/AppScenePhaseCoordinator.swift
  - apps/ios/BuyLedgerTests/PersistenceRecoveryTests.swift
  - apps/ios/BuyLedgerTests/RootFeatureTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrderEditView.swift
  - apps/ios/BuyLedger/Core/Persistence/ReconciliationStatusPersistence.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/States/DelayedProgressView.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderCreateTests.swift
  - shared/data-model/schema/LedgerOrder.yaml
  - apps/ios/BuyLedger/Core/Persistence/CurrencyMetadataPersistence.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLHeatmapDepth.swift
  - apps/ios/BuyLedger/Core/Domain/CurrencyCode.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersRegularViewMultiSelectBaseline.1.png
  - apps/ios/BuyLedger/Shared/Extensions/Decimal+Extensions.swift
  - apps/ios/BuyLedgerTests/SettingsFeatureTests.swift
  - apps/ios/BuyLedger/Core/Persistence/NameLookupRecord.swift
  - apps/ios/BuyLedger/Features/Insights/InsightsDateRange.swift
  - apps/ios/BuyLedgerTests/AppLockFeatureTests.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderStatus+Presentation.swift
  - apps/ios/BuyLedger/Features/Settings/AISummaryModelCatalog.swift
  - apps/ios/BuyLedgerTests/DesignSystemSourceScanTests.swift
  - apps/ios/BuyLedgerTests/OrdersFeaturePerformanceTests.swift
  - apps/ios/BuyLedger/Resources/Info.plist
  - apps/ios/BuyLedgerUITests/Screens/CampaignEditScreen.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLTypography.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/LedgerOrderItem.generated.swift
  - shared/data-model/fixtures/expected/swift/SampleProfile.generated.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignEditView.swift
  - apps/ios/BuyLedger/Features/App/RootTab.swift
  - apps/ios/BuyLedgerTests/LayerBoundaryTests.swift
  - apps/ios/BuyLedger/Features/Customers/CustomerRankBadgeStyle.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/CurrencyCode.generated.swift
  - apps/ios/BuyLedger/Shared/Extensions/Color+Extensions.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsFeature.swift
  - apps/ios/BuyLedger/Core/Persistence/CampaignRecord.swift
  - apps/ios/BuyLedger/Core/Diagnostics/CrashDiagnosticsClient.swift
  - apps/ios/BuyLedgerUITests/Support/Diagnostics.swift
  - apps/ios/BuyLedgerUITests/Support/AlertInteraction.swift
  - apps/ios/BuyLedgerTests/OrdersFilterOperationsTests.swift
  - apps/ios/BuyLedgerTests/OrderDraftTests.swift
  - apps/ios/BuyLedgerTests/AISummaryFeatureTests.swift
  - CLAUDE.md
  - shared/data-model/schema/CampaignStatus.yaml
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignDetailTests.swift
  - apps/ios/BuyLedgerUITests/Support/Scrolling.swift
  - apps/ios/BuyLedgerUITests/Tests/Performance/LaunchPerformanceTests.swift
  - apps/ios/BuyLedgerTests/OrdersFeatureTests.swift
  - apps/ios/BuyLedger/Shared/Extensions/Bundle+Extensions.swift
  - apps/ios/BuyLedger/Features/App/AppLockView.swift
  - apps/ios/BuyLedgerTests/FxFeatureTests.swift
  - apps/ios/BuyLedgerTests/CampaignReminderFailureTests.swift
  - README.md
  - apps/ios/BuyLedger/Features/Lookups/LookupNameEditorSheet.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewLongIdentifierBaseline.1.png
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/dashboardViewBaseline.1.png
  - apps/ios/BuyLedger/Core/Testing/BLUITestSeedProfile.swift
  - apps/ios/BuyLedger/Features/AISummary/AISummaryFeature.swift
  - apps/ios/BuyLedgerUITests/Screens/CampaignDetailScreen.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewMultiSelectBaseline.1.png
  - apps/ios/BuyLedgerTests/DashboardFeatureTests.swift
  - apps/ios/BuyLedgerUITests/Screens/CustomersScreen.swift
  - apps/ios/BuyLedgerUITests/Screens/PhotoViewerScreen.swift
  - apps/ios/BuyLedger/Core/Persistence/CurrencyMetadataRecord.swift
  - apps/ios/BuyLedgerTests/DashboardStatsTests.swift
  - apps/ios/BuyLedger/Features/App/RootView.swift
  - apps/ios/BuyLedger/Resources/Localizable.xcstrings
  - apps/ios/BuyLedgerUITests/Screens/RootNavigationScreen.swift
  - apps/ios/BuyLedger/Core/Persistence/PaymentMethodPersistence.swift
  - apps/ios/BuyLedger/Core/Persistence/PersistenceStoreQuarantine.swift
  - apps/ios/BuyLedgerUITests.xctestplan
  - apps/ios/BuyLedger/Features/Orders/Components/OrderDetailView.swift
  - shared/data-model/schema/CurrencyCode.yaml
  - apps/ios/BuyLedger/Features/Orders/Components/MergePhotoPickerSheet.swift
  - apps/ios/BuyLedger/Features/Settings/AppLanguage.swift
  - apps/ios/BuyLedger/Core/Testing/BLUITestSeedData.swift
  - apps/ios/BuyLedgerTests/OrderMergeTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLDonutSegment.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsSnapshot.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignCrudTests.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/FxTests.swift
  - apps/ios/BuyLedger/Core/Domain/OrderStatus.swift
tests:
  - shared/data-model/generator/test/datamodel-gen.test.ts
-->

---
### Requirement: Schema-version removal preserves the target fingerprint

Removing legacy versioned schemas SHALL NOT alter the attribute fingerprint of the retained target schema or the floor schema. The top-level model types and any frozen shadow types still referenced by the retained versions MUST remain byte-identical after removal, so that stores already at the target continue to open without triggering migration.

#### Scenario: Target store unaffected by removal

- **WHEN** legacy versions are removed without altering the target or floor schema definitions
- **THEN** a store already at the target opens with zero migration, identically to before the removal


<!-- @trace
source: prune-legacy-schema-versions
updated: 2026-05-30
code:
  - apps/apple/BuyLedger/Core/Persistence/BuyLedgerSchema.swift
  - apps/apple/BuyLedgerTests/SchemaMigrationTests.swift
  - CLAUDE.md
-->

---
### Requirement: On-disk migration regression coverage

The test suite SHALL include an on-disk regression test, distinct from in-memory tests, that persists a store at the floor version, reopens it with the current migration plan, and asserts all records survive with correct field values. This test SHALL also act as a guard that the target schema fingerprint is unchanged.

#### Scenario: Regression test detects a broken chain or perturbed fingerprint

- **WHEN** the migration chain is broken or the target schema fingerprint changes
- **THEN** the on-disk migration test fails, because records are missing or opening triggers an unexpected migration or throw


<!-- @trace
source: prune-legacy-schema-versions
updated: 2026-05-30
code:
  - apps/apple/BuyLedger/Core/Persistence/BuyLedgerSchema.swift
  - apps/apple/BuyLedgerTests/SchemaMigrationTests.swift
  - CLAUDE.md
-->

---
### Requirement: CloudKit sync invalidates per-device removal safety

The plan SHALL record that the per-device safety of removing pre-floor versions holds only while CloudKit sync is disabled. When sync is enabled, a destructive fallback on one device can propagate across the account, so schema-version removal MUST be re-evaluated before sync is turned on.

#### Scenario: Enabling sync requires re-evaluation

- **WHEN** CloudKit sync is enabled in the persistence configuration
- **THEN** schema-version removal decisions are re-evaluated before release, because the per-device "already at target is safe" reasoning no longer applies account-wide

<!-- @trace
source: prune-legacy-schema-versions
updated: 2026-05-30
code:
  - apps/apple/BuyLedger/Core/Persistence/BuyLedgerSchema.swift
  - apps/apple/BuyLedgerTests/SchemaMigrationTests.swift
  - CLAUDE.md
-->

---
### Requirement: Type-changing migrations preserve values through a custom stage

When a schema version changes the type of an existing attribute, the bridging stage SHALL be a custom (dump-and-restore) stage that maps every persisted value into the new shape without data loss. The V10 → V11 stage SHALL convert each order's single category string into a category list (a non-empty string becomes a one-element list; an empty string becomes an empty list), convert each order's campaign name into a campaign list (a non-empty name becomes a one-element list; the empty unassigned string becomes an empty list), and initialize the new merged-source list to empty for every migrated order. The V10 schema SHALL be frozen as an embedded shadow definition so its attribute fingerprint stays intact.

#### Scenario: Single-select values migrate into lists

- **WHEN** a V10 store is opened with the plan targeting V11
- **THEN** every order's category and campaign values are mapped into lists per the conversion rules and no record is lost

##### Example: V10 to V11 value mapping

| V10 category | V10 campaignName | V11 categories | V11 campaignNames | V11 mergedSourceIDs |
| ------------ | ---------------- | -------------- | ----------------- | ------------------- |
| "beauty"     | "May-JP"         | ["beauty"]     | ["May-JP"]        | []                  |
| "beauty"     | ""               | ["beauty"]     | []                | []                  |
| ""           | ""               | []             | []                | []                  |

#### Scenario: On-disk regression covers the custom stage

- **WHEN** the on-disk migration regression suite runs
- **THEN** it includes a store persisted at V10 that is reopened with the plan, asserting the list conversions above and the survival of every other field

<!-- @trace
source: add-order-merge
updated: 2026-06-07
code:
  - apps/apple/BuyLedger/Features/Orders/OrdersView.swift
  - apps/apple/BuyLedger/Features/Orders/OrdersCompactView.swift
  - apps/apple/BuyLedger/Features/Orders/OrdersMacView.swift
  - apps/apple/BuyLedgerTests/OrderMergeFeatureTests.swift
  - apps/apple/BuyLedger/Features/Orders/OrdersFeature.swift
  - apps/apple/BuyLedger/Features/Orders/Components/OrderRowView.swift
  - apps/apple/BuyLedger/Features/Orders/Components/OrderMergeCandidateSheet.swift
  - apps/apple/BuyLedger/Features/Orders/OrderMergeFeature.swift
-->

---
### Requirement: Entities dropped from the target schema stay frozen in retained versions

When an entity is removed from the target schema, every retained schema version that previously declared it SHALL continue to declare it as a frozen shadow type whose shape matches what that version originally persisted, and that version's model list SHALL reference the shadow rather than a top-level type. Removal SHALL be limited to entities that hold no rows in any installed store. The removed entity's top-level declaration MAY be deleted from the codebase once the shadows exist.

#### Scenario: Retained versions still declare the dropped entity

- **WHEN** the model lists of the retained schema versions are inspected after an entity is dropped from the target
- **THEN** every retained version that previously declared the entity still declares it, and the target version does not

#### Scenario: A store at a retained version migrates past the dropped entity

- **WHEN** an on-disk store persisted at a retained version that contains the dropped entity's table is opened with the plan targeting the version that omits it
- **THEN** migration succeeds and every record of every other entity is preserved with its field values intact

#### Scenario: Deleting a shadow breaks the chain visibly

- **WHEN** a frozen shadow for a dropped entity is removed from a retained version
- **THEN** the on-disk migration regression tests fail, rather than the breakage surfacing only on a user's device

<!-- @trace
source: schema-v17-storage-cleanup
updated: 2026-08-15
code:
  - apps/ios/BuyLedger/Core/Persistence/PersistenceError.swift
  - apps/ios/BuyLedger/Features/Customers/CustomerRankBadgeStyle.swift
  - apps/ios/BuyLedger/Core/Persistence/CurrencyMetadataRecord.swift
  - apps/ios/BuyLedger/Core/Persistence/NameLookupRecord.swift
  - apps/ios/BuyLedgerTests/OrdersFeatureTests.swift
  - apps/ios/BuyLedgerTests/OrdersFeaturePerformanceTests.swift
  - apps/ios/BuyLedger/Core/Persistence/CampaignPersistence.swift
  - apps/ios/BuyLedger.xctestplan
  - apps/ios/BuyLedgerUITests/Tests/Tools/QuoteTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLBarChartValue.swift
  - shared/data-model/fixtures/expected/swift/SampleStatus.generated.swift
  - shared/data-model/fixtures/expected/kotlin/SamplePreference.kt
  - apps/ios/BuyLedger/Features/AISummary/OllamaDTO.swift
  - shared/data-model/fixtures/expected/swift/SampleReceipt.generated.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/States/BLLoadFailureView.swift
  - apps/ios/BuyLedgerUITests/Screens/InsightsScreen.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewBaseline.1.png
  - apps/ios/BuyLedger/Features/Customers/CustomersView.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Images/BLPhotoViewer.swift
  - apps/ios/BuyLedgerTests/PersistenceFailureFeatureTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLDonutSegment.swift
  - apps/ios/BuyLedgerTests/PhotoDataProcessorTests.swift
  - apps/ios/BuyLedgerUITests/Tests/Tools/FxTests.swift
  - apps/ios/BuyLedger/Core/Networking/URLRequestBuilder.swift
  - shared/data-model/schema/OrderStatus.yaml
  - apps/ios/BuyLedgerTests/BLAccessibilityIDTests.swift
  - apps/ios/BuyLedgerTests/OrderEditFeatureTests.swift
  - shared/data-model/schema/CurrencyCode.yaml
  - apps/ios/BuyLedgerTests/DashboardFeatureTests.swift
  - apps/ios/BuyLedger/App/AppLaunchConfigurator.swift
  - apps/ios/BuyLedgerUITests/Support/LaunchOptions.swift
  - apps/ios/BuyLedger/Features/AISummary/AISummaryFeature.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersRegularViewMultiSelectBaseline.1.png
  - apps/ios/BuyLedgerUITests/Screens/CampaignsScreen.swift
  - shared/data-model/schema/PaymentMethodInfo.yaml
  - apps/ios/BuyLedger/Core/Persistence/CampaignRecord.swift
  - apps/ios/BuyLedger/Resources/Info.plist
  - apps/ios/BuyLedgerUITests/Support/BLUITestCase.swift
  - apps/ios/BuyLedgerTests/NumericInputGroupingScanTests.swift
  - apps/ios/BuyLedgerUITests/Tests/Insights/InsightsTests.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderMergeCandidateSheet.swift
  - apps/ios/BuyLedgerAccessibilityIDs/BLAccessibilityID.swift
  - apps/ios/BuyLedgerTests/AISummaryFeatureTests.swift
  - apps/ios/BuyLedgerUITests.xctestplan
  - shared/data-model/schema/LedgerOrderItem.yaml
  - apps/ios/BuyLedgerTests/OrderMergeTests.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestSeedProfile.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupManagementDestination.swift
  - apps/ios/BuyLedger/Resources/InfoPlist.xcstrings
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Tags/BLTagPill.swift
  - apps/ios/BuyLedgerUITests-Performance.xctestplan
  - apps/ios/BuyLedger/Core/Domain/Generated/Campaign.generated.swift
  - apps/ios/BuyLedgerTests/ColorContrast.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLTypography.swift
  - apps/ios/BuyLedger/Core/Domain/FxRateSnapshot.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/LedgerCustomer.generated.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/LedgerOrder.generated.swift
  - apps/ios/BuyLedgerTests/TestSuiteIntegrityTests.swift
  - apps/ios/BuyLedger/Features/Quote/QuoteView.swift
  - apps/ios/BuyLedger/Core/Dependencies/TelemetryClient.swift
  - apps/ios/BuyLedgerTests/OrdersFilterOperationsTests.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/AppLockTests.swift
  - apps/ios/BuyLedger/Core/Persistence/OrderRecord.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignDetailTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteViewBaseline.1.png
  - apps/ios/BuyLedgerUITests/Screens/AppLockScreen.swift
  - apps/ios/BuyLedger/Core/Dependencies/BiometricAuthClient.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/States/DelayedProgressView.swift
  - apps/ios/BuyLedgerTests/PersistenceRecoveryTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderRepository.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/CustomerTier.generated.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestConfiguration.swift
  - apps/ios/BuyLedgerUITests/Screens/PhotoViewerScreen.swift
  - apps/ios/BuyLedger/Shared/Localization/AppLanguage.swift
  - apps/ios/BuyLedger/Features/App/RootFeature.swift
  - apps/ios/BuyLedgerUITests/Screens/CustomersScreen.swift
  - apps/ios/BuyLedgerTests/LookupCatalogTests.swift
  - shared/data-model/fixtures/expected/swift/SamplePreference.generated.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Chips/BLFilterChip.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsView.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLMetrics.swift
  - apps/ios/BuyLedger/Core/Networking/APIError.swift
  - apps/ios/BuyLedger/Core/Persistence/OrderPersistence.swift
  - apps/ios/BuyLedger/Core/Sync/SyncMeta.swift
  - apps/ios/BuyLedger/Shared/Extensions/Bundle+Extensions.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignEditFeature.swift
  - apps/ios/BuyLedger/Core/Persistence/PaymentMethodRecord.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignDetailView.swift
  - apps/ios/BuyLedger/Core/Domain/OrderSummary.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Images/BLPhotoThumbnail.swift
  - apps/ios/BuyLedger/Core/Dependencies/CalendarReminderClient.swift
  - apps/ios/BuyLedgerTests/OrdersSearchCancellationTests.swift
  - shared/data-model/README.md
  - shared/data-model/fixtures/expected/typescript/SampleReceipt.ts
  - apps/ios/BuyLedger/Features/Lookups/LookupCatalog.swift
  - apps/ios/BuyLedgerTests/AppConfigurationTests.swift
  - apps/ios/BuyLedger/Shared/Extensions/Color+Extensions.swift
  - shared/data-model/fixtures/expected/typescript/SampleProfile.ts
  - shared/data-model/fixtures/expected/kotlin/SampleQuote.kt
  - apps/ios/BuyLedgerTests/SettingsFeatureTests.swift
  - apps/ios/BuyLedger/Features/Dashboard/DashboardView.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersView.swift
  - shared/data-model/fixtures/expected/swift/SampleSequence.generated.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsSnapshot.swift
  - apps/ios/BuyLedgerTests/PrivacyManifestTests.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderDetailView.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderSelectableRow.swift
  - apps/ios/BuyLedgerTests/OrderPersistenceTests.swift
  - apps/ios/BuyLedger/Features/Dashboard/DashboardStats.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrderItem.swift
  - apps/ios/BuyLedgerTests/ExchangeRateClientTests.swift
  - apps/ios/BuyLedger/Features/More/MoreView.swift
  - apps/ios/CLAUDE.md
  - shared/data-model/fixtures/expected/swift/SampleProfile.generated.swift
  - apps/ios/BuyLedger/App/AppDelegate.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLTone.swift
  - apps/ios/BuyLedgerUITests/Screens/OptionPickerScreen.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLBarChart.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLFormatters.swift
  - apps/ios/BuyLedgerTests/BLUITestConfigurationTests.swift
  - apps/ios/BuyLedger/Features/App/SidebarBadgeCounts.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrdersListTests.swift
  - apps/ios/BuyLedgerTests/TestDependencies.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/ViewModifiers/BLHeroCardBackground.swift
  - apps/ios/BuyLedger/Core/Testing/BLUITestSeedData.swift
  - apps/ios/BuyLedger/Core/Domain/OrderStatus.swift
  - apps/ios/BuyLedgerTests/OllamaClientTests.swift
  - apps/ios/BuyLedgerUITests/Screens/OrdersScreen.swift
  - apps/ios/BuyLedger/Core/Networking/ExchangeRateDTO.swift
  - apps/ios/BuyLedgerUITests/Screens/CampaignEditScreen.swift
  - apps/ios/BuyLedgerTests/QuoteFeatureTests.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrdersToolbarContent.swift
  - apps/ios/BuyLedgerTests/OrderStatusTests.swift
  - apps/ios/BuyLedgerTests/AppLockFeatureTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/CampaignRepository.swift
  - apps/ios/BuyLedger/Core/Testing/BLUITestConfiguration.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Progress/BLProgressBar.swift
  - shared/data-model/fixtures/expected/kotlin/SampleSequence.kt
  - apps/ios/BuyLedgerTests/LocalizationCatalogTests.swift
  - apps/ios/BuyLedgerTests/SchemaMigrationTests.swift
  - shared/data-model/fixtures/expected/kotlin/SampleStatus.kt
  - apps/ios/BuyLedger/Features/Settings/AppLanguage.swift
  - apps/ios/BuyLedgerTests/BLPhotoViewerTests.swift
  - apps/ios/BuyLedger/Core/Persistence/ReconciliationStatusPersistence.swift
  - apps/ios/BuyLedger/Core/Networking/HTTPMethod.swift
  - apps/ios/BuyLedger/Core/Domain/FxRates.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupManagementView.swift
  - apps/ios/BuyLedgerUITests/Tests/Smoke/HarnessSelfCheckTests.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/CampaignStatus.generated.swift
  - apps/ios/BuyLedger/Shared/Extensions/Decimal+Extensions.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderFilterSheet.swift
  - apps/ios/BuyLedgerUITests/Screens/RootNavigationScreen.swift
  - apps/ios/BuyLedger/Core/Persistence/BuyLedgerSchema.swift
  - apps/ios/BuyLedgerTests/InsightsFeatureTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrderDetailPath.swift
  - apps/ios/BuyLedger/Features/App/AppLockView.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignSummary.swift
  - apps/ios/BuyLedger/Features/FX/FxView.swift
  - apps/ios/BuyLedgerUITests/Support/AlertInteraction.swift
  - apps/ios/BuyLedgerUITests/Support/Diagnostics.swift
  - apps/ios/BuyLedgerTests/OrdersBatchOperationsTests.swift
  - apps/ios/BuyLedger/Features/Quote/QuoteFeature.swift
  - apps/ios/BuyLedger/Features/App/AppLockFeature.swift
  - apps/ios/BuyLedgerTests/OrderMergeFeatureTests.swift
  - apps/ios/BuyLedgerUITests/Support/MenuInteraction.swift
  - apps/ios/README.md
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderMergeTests.swift
  - apps/ios/BuyLedgerTests/BiometricAuthClientTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrderDatePeriod.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLPalette.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Status/BLStatusPill.swift
  - apps/ios/BuyLedger/Features/Orders/LedgerOrder+OrderMutation.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/LedgerOrderItem.generated.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignFeature.swift
  - apps/ios/BuyLedger/Features/App/RootTabLayout.swift
  - shared/data-model/fixtures/schema/sample-orders.yaml
  - apps/ios/BuyLedger/App/BuyLedgerApp.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/OrderStatus.generated.swift
  - apps/ios/BuyLedger/Features/FX/ExchangeRateDTO.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupManagementFeature.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/CurrencyCode.generated.swift
  - apps/ios/BuyLedgerUITests/Screens/QuoteScreen.swift
  - shared/data-model/fixtures/expected/kotlin/SampleReceipt.kt
  - apps/ios/BuyLedgerTests/OrdersLoadStateTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewLongIdentifierBaseline.1.png
  - apps/ios/BuyLedgerUITests/KeyboardDismissTests.swift
  - apps/ios/BuyLedgerUITests/Screens/SettingsScreen.swift
  - apps/ios/BuyLedgerTests/OrderEditFocusTests.swift
  - apps/ios/BuyLedgerTests/ProjectionWriteBoundaryTests.swift
  - apps/ios/BuyLedger/Features/AISummary/OllamaClient.swift
  - apps/ios/BuyLedger/Features/Orders/OrderEditView.swift
  - apps/ios/BuyLedgerTests/PersistenceErrorContractTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersCompactView.swift
  - apps/ios/BuyLedgerUITests/Screens/DashboardScreen.swift
  - apps/ios/BuyLedger/Core/Persistence/CategoryPersistence.swift
  - apps/ios/BuyLedger/Core/Domain/OrderMerge.swift
  - apps/ios/BuyLedger/Features/Dashboard/DashboardFeature.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Buttons/BLButtonStyle.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Cards/BLCard.swift
  - apps/ios/BuyLedgerUITests/Support/TextInput.swift
  - apps/ios/BuyLedger/Core/Dependencies/PhotoClient.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/quoteViewRateUnavailable.1.png
  - apps/ios/BuyLedger/Features/Orders/Components/OrderFormatters.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignListView.swift
  - apps/ios/BuyLedgerTests/AppScenePhaseCoordinatorTests.swift
  - apps/ios/BuyLedgerUITests/Screens/MergeFlowScreen.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderCreateTests.swift
  - apps/ios/BuyLedger/Features/Insights/InsightsStats.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestHarness.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestDependencyOverrides.swift
  - shared/data-model/fixtures/expected/typescript/SampleSequence.ts
  - apps/ios/BuyLedgerUITests/PhotoViewerPagingTests.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignCrudTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersFilterOperations.swift
  - apps/ios/BuyLedger/Shared/Media/PhotoDataProcessor.swift
  - apps/ios/BuyLedgerUITests/Screens/OrderEditScreen.swift
  - shared/data-model/schema/PaymentReceiptStatus.yaml
  - shared/data-model/schema/LedgerOrder.yaml
  - apps/ios/BuyLedgerUITests/Support/Waiting.swift
  - apps/ios/BuyLedger/Resources/GoogleService-Info.example.plist
  - apps/ios/BuyLedger/Core/Testing/BLUITestHarness.swift
  - apps/ios/BuyLedger/Core/Persistence/CurrencyMetadataPersistence.swift
  - apps/ios/BuyLedger/Core/Networking/AppConfiguration.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersMergeFlowOperations.swift
  - apps/ios/BuyLedger/Shared/Extensions/Image+Extensions.swift
  - shared/data-model/fixtures/expected/swift/SampleGrade.generated.swift
  - apps/ios/BuyLedger/Core/Dependencies/NameLookupOperations.swift
  - apps/ios/BuyLedgerUITests/Screens/Screen.swift
  - shared/data-model/fixtures/expected/kotlin/SampleGrade.kt
  - apps/ios/BuyLedger.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved
  - apps/ios/BuyLedgerTests/CampaignPersistenceTests.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderEditDirtyTests.swift
  - apps/ios/BuyLedgerTests/CurrencyMetadataCacheTests.swift
  - apps/ios/BuyLedgerTests/InsightsStatsTests.swift
  - apps/ios/BuyLedgerTests/RootFeatureTests.swift
  - apps/ios/BuyLedger/Features/Insights/InsightsDateRange.swift
  - apps/ios/BuyLedgerUITests/Tests/Customers/CustomersTests.swift
  - .github/workflows/ci.yml
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/persistenceFailureViewBaseline.1.png
  - apps/ios/BuyLedgerTests/CampaignFeatureTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Avatar/BLAvatar.swift
  - AGENTS.md
  - apps/ios/BuyLedger/Features/Orders/Components/OptionPickerSheet.swift
  - apps/ios/BuyLedger/Features/Orders/OrderEditFeature.swift
  - apps/ios/BuyLedgerUITests/Tests/Performance/LaunchPerformanceTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrderMergeFeature.swift
  - apps/ios/BuyLedgerTests/CampaignSummaryTests.swift
  - apps/ios/BuyLedger/Core/Diagnostics/CrashDiagnosticsClient.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupNameEditorSheet.swift
  - apps/ios/BuyLedger/Core/Dependencies/PaymentMethodRepository.swift
  - shared/data-model/fixtures/expected/typescript/SamplePreference.ts
  - apps/ios/BuyLedger.xcodeproj/project.pbxproj
  - apps/ios/BuyLedgerTests/LookupManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewBaseline.1.png
  - apps/ios/BuyLedger/Features/FX/FxRates.swift
  - apps/ios/BuyLedgerTests/ContrastComplianceTests.swift
  - apps/ios/BuyLedger/Core/Persistence/ReconciliationStatusRecord.swift
  - apps/ios/BuyLedger/Features/Settings/AISummaryModelCatalog.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewMultiSelectBaseline.1.png
  - apps/ios/BuyLedger/Features/Insights/InsightsView.swift
  - apps/ios/BuyLedger/Core/Dependencies/CurrencyMetadataRepository.swift
  - apps/ios/BuyLedgerTests/BLFormattersTests.swift
  - apps/ios/BuyLedger/Core/Persistence/PersistenceStoreQuarantine.swift
  - apps/ios/BuyLedger/Core/Domain/Campaign.swift
  - apps/ios/BuyLedger/Core/Persistence/CampaignReminderRecord.swift
  - apps/ios/BuyLedger/Features/App/AppScenePhaseCoordinator.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignFormatters.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrder.swift
  - shared/data-model/fixtures/expected/typescript/SampleGrade.ts
  - shared/data-model/fixtures/schema/sample-trait-matrix.yaml
  - apps/ios/BuyLedger/Core/Testing/BLUITestDependencyOverrides.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLDonutChart.swift
  - apps/ios/BuyLedger/Core/Dependencies/CategoryRepository.swift
  - apps/ios/BuyLedger/Core/Persistence/CategoryRecord.swift
  - apps/ios/BuyLedger/Core/Persistence/CampaignReminderPersistence.swift
  - apps/ios/BuyLedger/App/Testing/BLUITestSeedData.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Pickers/OptionPickerSheet.swift
  - apps/ios/BuyLedger/Features/App/PersistenceFailureView.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/ViewModifiers/BLCardShadow.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/States/BLDelayedProgressView.swift
  - shared/data-model/fixtures/schema/sample-enums.yaml
  - shared/data-model/generator/src/datamodel-gen.ts
  - apps/ios/BuyLedger/Features/Insights/InsightsFeature.swift
  - apps/ios/BuyLedger/Core/Persistence/PersistenceStoreQuarantineClient.swift
  - apps/ios/BuyLedger/Core/Persistence/NameLookupPersistence.swift
  - apps/ios/BuyLedger/Core/Domain/CurrencyCode.swift
  - apps/ios/BuyLedger/Core/Testing/BLUITestSeedProfile.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/OrderDetailTests.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/PaymentMethodInfo.generated.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLStatusHue.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersFeature.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/BLHeatmapDepth.swift
  - apps/ios/BuyLedger/Features/App/RootSidebarLayout.swift
  - apps/ios/BuyLedger/Features/Customers/CustomersFeature.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/Money.generated.swift
  - shared/data-model/fixtures/expected/swift/SampleQuote.generated.swift
  - shared/data-model/schema/CustomerTier.yaml
  - apps/ios/BuyLedgerUITests/Tests/Smoke/LaunchSmokeTests.swift
  - shared/data-model/schema/Campaign.yaml
  - apps/ios/BuyLedgerUITests/Screens/CampaignDetailScreen.swift
  - apps/ios/BuyLedgerTests/CampaignEditFeatureTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/OpenSettingsClient.swift
  - apps/ios/BuyLedger/Resources/Localizable.xcstrings
  - apps/ios/BuyLedger/Features/Settings/SettingsStorage.swift
  - apps/ios/BuyLedger/Features/AISummary/AISummaryView.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/PaymentReceiptStatus.generated.swift
  - apps/ios/BuyLedger/Features/Orders/Components/PaymentMethodEditorSheet.swift
  - shared/data-model/schema/Money.yaml
  - apps/ios/BuyLedgerTests/SnapshotTests.swift
  - apps/ios/BuyLedger.xcodeproj/xcshareddata/xcschemes/BuyLedger.xcscheme
  - apps/ios/BuyLedger/Features/Orders/Components/MergePhotoPickerSheet.swift
  - apps/ios/BuyLedger/Features/App/RootTab.swift
  - apps/ios/BuyLedgerTests/CampaignIntegrationTests.swift
  - apps/ios/BuyLedger/Features/Settings/SettingsFeature.swift
  - apps/ios/BuyLedgerTests/DashboardStatsTests.swift
  - apps/ios/BuyLedgerUITests/Support/Assertions.swift
  - apps/ios/BuyLedger/Features/Lookups/LookupKind.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Charts/BLSparkline.swift
  - apps/ios/BuyLedgerTests/OrderCalculationTests.swift
  - shared/data-model/fixtures/expected/typescript/SampleStatus.ts
  - README.md
  - apps/ios/BuyLedgerTests/PaymentMethodPersistenceTests.swift
  - apps/ios/BuyLedger/Features/App/PersistenceFailureFeature.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Badges/BLBadge.swift
  - shared/data-model/schema/FxRateSnapshot.yaml
  - apps/ios/BuyLedgerTests/CampaignReminderFailureTests.swift
  - apps/ios/BuyLedger/Core/Dependencies/ReconciliationStatusRepository.swift
  - apps/ios/BuyLedgerUITests/Support/AppNavigator.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderStatus+Presentation.swift
  - apps/ios/BuyLedger/Features/FX/FxFeature.swift
  - apps/ios/BuyLedger/Features/Orders/OrderDraft.swift
  - apps/ios/BuyLedgerTests/LayerBoundaryTests.swift
  - apps/ios/BuyLedgerTests/FxFeatureTests.swift
  - apps/ios/BuyLedger/Core/Sync/SyncQueueItem.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/FxRateSnapshot.generated.swift
  - apps/ios/BuyLedger/Core/Dependencies/CampaignReminderRepository.swift
  - apps/ios/BuyLedger/Features/Orders/OrderStatusFilter.swift
  - apps/ios/BuyLedgerUITests/Tests/Orders/AISummaryTests.swift
  - apps/ios/BuyLedgerUITests/Support/SheetInteraction.swift
  - apps/ios/BuyLedgerUITests/Support/ValueParsing.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Foundations/ViewModifiers/BLTypographyModifier.swift
  - apps/ios/BuyLedger/Features/App/RootView.swift
  - shared/data-model/schema/LedgerCustomer.yaml
  - apps/ios/BuyLedger/Core/Persistence/OrderSourcePersistence.swift
  - apps/ios/BuyLedger/Core/Persistence/PersistenceContainer.swift
  - apps/ios/BuyLedger/Features/Orders/Components/OrderRowView.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrder+Samples.swift
  - shared/data-model/schema/CampaignStatus.yaml
  - apps/ios/BuyLedgerTests/InsightsAttributionTests.swift
  - apps/ios/BuyLedgerUITests/Screens/AISummaryScreen.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/dashboardViewBaseline.1.png
  - apps/ios/BuyLedgerTests/OrderDraftTests.swift
  - apps/ios/BuyLedger/Core/Networking/ExchangeRateClient.swift
  - apps/ios/BuyLedger/Core/Domain/Campaign+Samples.swift
  - shared/data-model/fixtures/expected/kotlin/SampleProfile.kt
  - apps/ios/BuyLedger/Core/Persistence/OrderSourceRecord.swift
  - apps/ios/BuyLedger/Features/Campaigns/CampaignEditView.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersBatchOperations.swift
  - apps/ios/BuyLedgerTests/ColorContrastTests.swift
  - apps/ios/BuyLedger/Shared/DesignSystem/Components/Forms/PaymentMethodEditorSheet.swift
  - apps/ios/BuyLedger/Core/Persistence/PaymentMethodPersistence.swift
  - apps/ios/BuyLedger/Features/FX/ExchangeRateClient.swift
  - apps/ios/BuyLedger/Resources/PrivacyInfo.xcprivacy
  - apps/ios/BuyLedgerUITests/Support/Scrolling.swift
  - apps/ios/BuyLedger/Core/Networking/HTTPClient.swift
  - apps/ios/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewLongContentBaseline.1.png
  - apps/ios/BuyLedgerTests/HTTPClientTests.swift
  - CLAUDE.md
  - apps/ios/BuyLedgerUITests/Screens/OrderDetailScreen.swift
  - apps/ios/BuyLedger/Core/Dependencies/OrderSourceRepository.swift
  - apps/ios/BuyLedgerTests/NameLookupPersistenceTests.swift
  - apps/ios/BuyLedgerUITests/Screens/FxScreen.swift
  - apps/ios/BuyLedgerTests/AccessibilityConventionScanTests.swift
  - apps/ios/BuyLedgerTests/APIErrorMappingTests.swift
  - shared/data-model/fixtures/expected/typescript/SampleQuote.ts
  - apps/ios/BuyLedgerTests/DesignSystemSourceScanTests.swift
  - apps/ios/BuyLedgerTests/CustomersFeatureTests.swift
  - apps/ios/BuyLedger/Features/Orders/OrdersFeature+StateQuery.swift
  - apps/ios/BuyLedgerUITests/Tests/Campaigns/CampaignListTests.swift
  - apps/ios/BuyLedgerTests/CalendarReminderTests.swift
tests:
  - shared/data-model/generator/test/datamodel-gen.test.ts
-->

---
### Requirement: Value shapes stored in persisted records are locked by a test

Value types that a SwiftData record stores as embedded values, and enums or codes whose raw strings a record stores, SHALL have their stored shape locked by a unit test that compares against literal values. When retained schema versions reference such a type directly instead of freezing a copy, a change to its keys or stored properties changes how every retained version reads existing rows at once, and opening a store that the same build created does not detect it.

The locked shape SHALL cover the encoded keys and the stored property list of each embedded struct, the raw value of every case of each persisted enum, and the code strings of the built-in currency constants. Adding an enum case SHALL only require updating the literal values. Removing or renaming a key, a stored property, or a raw value SHALL be made deliberately, together with the schema migration it requires. A value type that becomes embedded in a persisted record SHALL be added to the test in the same change.

#### Scenario: An embedded item keeps its encoded keys

- **WHEN** an order item is encoded, and an encoded item without an identifier is decoded
- **THEN** the encoded output contains exactly the name, quantity, and unit price keys and no identifier key, and the decoded item has the same name, quantity, and unit price

##### Example: order item encoding

- **GIVEN** an order item with a fixed identifier, named "Tote", with quantity 2 and unit price 1200
- **WHEN** it is encoded with sorted keys
- **THEN** the output is {"name":"Tote","quantity":2,"unitPrice":1200}

#### Scenario: An embedded customer keeps its keys and stored properties

- **WHEN** an order customer is encoded and its stored properties are listed in declaration order
- **THEN** the encoded keys are initials, name, and tier, and the stored properties are name, initials, and tier with the types text, text, and customer tier

#### Scenario: Persisted raw values stay fixed

- **WHEN** the raw values of every case of the order status, customer tier, campaign status, and payment receipt status are listed, together with the codes of the built-in currency constants
- **THEN** each set equals its literal expectation, and a case added to an enum that cannot enumerate its cases is caught because the test maps every case exhaustively

#### Scenario: An accidental shape change fails the test

- **GIVEN** the shape test passes on the current source
- **WHEN** the order item's custom encoding is temporarily replaced by the synthesized encoding
- **THEN** the shape test fails

<!-- @trace
source: remove-data-model-codegen
updated: 2026-11-15
code:
  - apps/ios/BuyLedgerTests/Guards/ActionGrouping/ActionGroupingScanTests.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/CampaignStatus.generated.swift
  - shared/data-model/schema/CustomerTier.yaml
  - apps/ios/BuyLedger/Core/Domain/LedgerOrder.swift
  - shared/data-model/README.md
  - shared/data-model/fixtures/expected/swift/SampleGrade.generated.swift
  - shared/data-model/generator/bun.lock
  - shared/data-model/fixtures/expected/swift/SampleSequence.generated.swift
  - CLAUDE.md
  - shared/data-model/fixtures/expected/swift/SampleMetadata.generated.swift
  - shared/data-model/fixtures/expected/typescript/SampleProfile.ts
  - shared/data-model/fixtures/expected/kotlin/SamplePreference.kt
  - shared/data-model/schema/OrderStatus.yaml
  - shared/data-model/generator/tsconfig.json
  - apps/ios/BuyLedger/Core/Domain/CurrencyCode.swift
  - apps/ios/BuyLedger/Features/Insights/Domain/InsightsStats+Trend.swift
  - .github/workflows/ci.yml
  - apps/ios/BuyLedgerTests/Guards/TaskFinishConventionScanTests.swift
  - shared/data-model/fixtures/expected/typescript/SampleTag.ts
  - shared/data-model/generator/package.json
  - shared/data-model/schema/PaymentReceiptStatus.yaml
  - apps/ios/BuyLedgerTests/Guards/LayerBoundary/LayerBoundaryScanner.swift
  - shared/data-model/fixtures/expected/kotlin/SampleQuote.kt
  - apps/ios/BuyLedgerTests/Core/Persistence/PersistedValueShapeTests.swift
  - shared/data-model/fixtures/expected/swift/SampleQuote.generated.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/CurrencyCode.generated.swift
  - apps/ios/BuyLedger/Core/Domain/PaymentMethodInfo.swift
  - shared/data-model/fixtures/expected/typescript/SampleQuote.ts
  - shared/data-model/schema/LedgerCustomer.yaml
  - shared/data-model/fixtures/codegen.yaml
  - shared/data-model/fixtures/expected/typescript/SamplePreference.ts
  - shared/data-model/schema/LedgerOrderItem.yaml
  - AGENTS.md
  - apps/ios/BuyLedger/Core/Domain/FxRateSnapshot.swift
  - apps/ios/BuyLedgerTests/Guards/BottomBarPlacementScanTests.swift
  - shared/data-model/fixtures/expected/swift/SamplePreference.generated.swift
  - shared/data-model/fixtures/expected/swift/SampleStatus.generated.swift
  - shared/data-model/fixtures/expected/typescript/SampleStatus.ts
  - apps/ios/README.md
  - apps/ios/BuyLedger/Core/Domain/Generated/LedgerOrderItem.generated.swift
  - shared/data-model/fixtures/expected/kotlin/SampleSequence.kt
  - shared/data-model/fixtures/schema/sample-enums.yaml
  - apps/ios/BuyLedgerTests/Guards/AccessibilityConventionScanTests.swift
  - README.md
  - apps/ios/BuyLedger/Core/Domain/CustomerTier.swift
  - shared/data-model/fixtures/expected/typescript/SampleMetadata.ts
  - apps/ios/BuyLedger/Features/Insights/Domain/InsightsTrend.swift
  - apps/ios/BuyLedgerTests/Guards/Scanning/SwiftSourceFiles.swift
  - shared/data-model/fixtures/expected/swift/SampleReceipt.generated.swift
  - apps/ios/CLAUDE.md
  - apps/ios/BuyLedger/Core/Domain/Generated/LedgerCustomer.generated.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrderItem.swift
  - apps/ios/BuyLedgerTests/Guards/NumericInputGroupingScanTests.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/FxRateSnapshot.generated.swift
  - shared/data-model/fixtures/schema/sample-orders.yaml
  - shared/data-model/schema/CurrencyCode.yaml
  - apps/ios/BuyLedger/Core/Domain/CampaignStatus.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/PaymentReceiptStatus.generated.swift
  - shared/data-model/fixtures/expected/typescript/SampleOrder.ts
  - shared/data-model/fixtures/expected/typescript/SampleReceipt.ts
  - shared/data-model/schema/Money.yaml
  - shared/data-model/schema/PaymentMethodInfo.yaml
  - shared/data-model/CLAUDE.md
  - shared/data-model/fixtures/expected/kotlin/SampleMetadata.kt
  - apps/ios/BuyLedger/Core/Domain/Generated/PaymentMethodInfo.generated.swift
  - shared/data-model/fixtures/expected/kotlin/SampleTag.kt
  - shared/data-model/fixtures/schema/sample-trait-matrix.yaml
  - .archify/architecture-buyledger-20261115-181531/candidate.json
  - apps/ios/BuyLedger/Core/Domain/Generated/LedgerOrder.generated.swift
  - shared/data-model/codegen.yaml
  - shared/data-model/fixtures/expected/kotlin/SampleProfile.kt
  - shared/data-model/fixtures/expected/kotlin/SampleReceipt.kt
  - shared/data-model/fixtures/expected/kotlin/SampleStatus.kt
  - apps/ios/BuyLedger/Features/Insights/Domain/InsightsStats.swift
  - .archify/architecture-buyledger-20261115-181531/buyledger.html
  - .archify/architecture-buyledger-20261024-115559/candidate.json
  - apps/ios/BuyLedger/Core/Domain/Generated/OrderStatus.generated.swift
  - shared/data-model/fixtures/expected/swift/SampleProfile.generated.swift
  - shared/data-model/fixtures/expected/kotlin/SampleGrade.kt
  - shared/data-model/generator/src/datamodel-gen.ts
  - .archify/architecture-buyledger-20261024-115559/buyledger.html
  - apps/ios/BuyLedger/Core/Domain/Generated/Money.generated.swift
  - shared/data-model/fixtures/expected/swift/SampleTag.generated.swift
  - shared/data-model/fixtures/expected/typescript/SampleSequence.ts
  - shared/data-model/schema/FxRateSnapshot.yaml
  - apps/ios/BuyLedger/Core/Domain/LedgerCustomer.swift
  - apps/ios/BuyLedger/Core/Domain/OrderStatus.swift
  - apps/ios/BuyLedger/Core/Domain/Campaign.swift
  - shared/data-model/schema/Campaign.yaml
  - shared/data-model/schema/LedgerOrder.yaml
  - apps/ios/BuyLedgerTests/Guards/ViewAnimationSwitchScanTests.swift
  - apps/ios/BuyLedger/Core/Domain/Generated/CustomerTier.generated.swift
  - shared/data-model/fixtures/expected/kotlin/SampleOrder.kt
  - apps/ios/BuyLedgerTests/Guards/ActionGrouping/ActionGroupingScanner.swift
  - apps/ios/BuyLedgerTests/Guards/AccessibilityIdentifier/AccessibilityIdentifierScanTests.swift
  - shared/data-model/schema/CampaignStatus.yaml
  - apps/ios/BuyLedger/Core/Domain/Generated/Campaign.generated.swift
  - shared/data-model/fixtures/expected/typescript/SampleGrade.ts
  - apps/ios/BuyLedgerTests/Guards/LayerBoundary/LayerBoundaryTests.swift
  - shared/data-model/fixtures/expected/swift/SampleOrder.generated.swift
  - apps/ios/BuyLedger/Core/Domain/PaymentReceiptStatus.swift
tests:
  - shared/data-model/generator/test/datamodel-gen.test.ts
-->

---
### Requirement: Retained schema version shapes are locked by a test

When a later schema version changes a top-level model type, every retained version that referenced it SHALL keep declaring the shape it originally persisted by referencing a frozen shadow type instead. A shadow of a retained version SHALL be built from raw values rather than from a domain type, so that changing a domain type never changes how a retained version reads or writes its rows.

A test SHALL lock the shape of every retained version. For each entity of a version it SHALL compare the attribute names, types, optionality and attribute options (including the original name and uniqueness), the indices, the uniqueness constraints, and the entity version hashes against literal values, and SHALL fail on any difference, naming the version and the entity. The literal values of a version SHALL be captured while that version still references the top-level types, and the work that later freezes that version SHALL NOT edit them, so that a shadow copied with a missing index or attribute option fails the test instead of being compared with itself. An on-disk migration test alone SHALL NOT be taken as evidence that a frozen shape is unchanged, because a store opens even when a shadow omits an index.

#### Scenario: A frozen shadow that omits an index fails the test

- **WHEN** the frozen V16 order source shadow is declared without the index on its name
- **THEN** the shape test fails, naming V16 and the order source entity, while the on-disk migration tests still pass

#### Scenario: Changing an attribute of a retained version fails the test

- **WHEN** the type of one attribute of the V16 order shadow is changed
- **THEN** the shape test fails, naming V16 and the order entity

#### Scenario: Retained shadows do not read a domain type

- **WHEN** the shadows of the retained versions are inspected
- **THEN** none of them is constructed from an order domain value, and the migration tests build their older stores from raw values

##### Example: versions locked after this change

| Version | Role | Order entity | Order source and payment method entities |
| --- | --- | --- | --- |
| V15 | floor | frozen shadow built from raw values | frozen shadows |
| V16 | retained | frozen shadow built from raw values | frozen shadows |
| V17 | target | top-level type | top-level types |

<!-- @trace
source: 01-fee-prep-refactor
updated: 2026-11-18
code:
  - .github/workflows/ci.yml
  - apps/ios/BuyLedger/App/Testing/Overrides/DependencyValues+BLUITestLookupOverrides.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData+CategoryFilterLarge.swift
  - apps/ios/BuyLedger/App/Testing/Seed/BLUITestSeedData.swift
  - apps/ios/BuyLedger/App/Testing/TestDoubles/BLUITestLoadSource.swift
  - apps/ios/BuyLedger/Core/Domain/LedgerOrder.swift
  - apps/ios/BuyLedger/Core/Domain/OrderMerge.swift
  - apps/ios/BuyLedger/Core/Domain/PaymentMethodFlags.swift
  - apps/ios/BuyLedger/Core/Domain/PaymentMethodInfo.swift
  - apps/ios/BuyLedger/Core/Persistence/Database/BuyLedgerSchema.swift
  - apps/ios/BuyLedger/Core/Persistence/Records/PaymentMethodRecord.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/LookupRecordDispatch.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/LookupService.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/NameLookupRecords.swift
  - apps/ios/BuyLedger/Features/Lookups/Data/PaymentMethodRecords.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/LookupCatalog.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/LookupCatalogKind.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/LookupCatalogReadResult.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/LookupItemRename.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/LookupKind.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/LookupManagedKind.swift
  - apps/ios/BuyLedger/Features/Lookups/Domain/PaymentMethodEditResult.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupAddFormSheet.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupAlerts.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupItemList.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupItemOperations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupItemRow.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupNameEditorSheet.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupPresentationQueue.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupRenameFormSheet.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupRenameOutcome.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/LookupWriteFailure.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Components/PaymentMethodEditFormSheet.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/LookupAddForm/LookupAddFormFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/LookupCatalog/LookupCatalogFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceManagement/OrderSourceManagementFeature+Destination.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceManagement/OrderSourceManagementFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceManagement/OrderSourceManagementPresentations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/OrderSourceManagement/OrderSourceManagementView.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodCorrection/PaymentMethodCorrectionFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodManagement/PaymentMethodEditFormSheet.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodManagement/PaymentMethodManagementFeature+Destination.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodManagement/PaymentMethodManagementFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodManagement/PaymentMethodManagementPresentations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/PaymentMethodManagement/PaymentMethodManagementView.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/LookupItemOperations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/LookupManagementFeature+Destination.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/LookupManagementFeature.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/Views/LookupItemList.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/Views/LookupItemRow.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/Views/LookupManagementPresentations.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/Views/LookupManagementView.swift
  - apps/ios/BuyLedger/Features/Lookups/Presentation/Root/Views/LookupNameEditorSheet.swift
  - apps/ios/BuyLedger/Features/More/Presentation/Root/MoreFeature.swift
  - apps/ios/BuyLedger/Features/More/Presentation/Root/MoreView.swift
  - apps/ios/BuyLedger/Features/Orders/Domain/LedgerOrder+OrderMutation.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/Models/OrderDraft+WriteResult.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/Operations/OrderEditOptionNormalizer.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/OrderEditFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/Views/Sections/OrderEditCostSection.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderEdit/Views/Sections/OrderEditPaymentSection.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderList/Queries/OrdersListQuery.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderWrites/OrderMergeSavePlan.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrderWrites/OrderWritesFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/OrdersPresentation/OrdersPresentationFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/OrdersFeature.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersContainerPlan+Presentation.swift
  - apps/ios/BuyLedger/Features/Orders/Presentation/Root/Plans/OrdersMergeFlowOperations.swift
  - apps/ios/BuyLedgerTests/Core/Domain/LedgerOrderRebuildTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/OrderMergeTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/PaymentMethodFlagsTests.swift
  - apps/ios/BuyLedgerTests/Core/Domain/PaymentMethodInfoTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/SchemaMigrationTests.swift
  - apps/ios/BuyLedgerTests/Core/Persistence/SchemaShapeGuardTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureCampaignLoadingTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureDefaultCurrencyTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLoadRequestsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogAdditionFormsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogAdditionsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogRequestsTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupCatalogTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupRenameTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeatureLookupSyncTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeaturePaymentMethodCorrectionTests.swift
  - apps/ios/BuyLedgerTests/Features/App/RootFeaturePaymentMethodRenameTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupAddFormFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupCatalogFeatureAdditionsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupCatalogFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupCatalogTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupItemRenameTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeatureAlertTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeatureFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeatureFormsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeaturePaymentMethodCorrectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeaturePaymentMethodStoredOrdersTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupRenameFormFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceCatalogResultTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServicePaymentMethodAtomicityTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServicePaymentMethodEditsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServicePaymentMethodSelectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServicePaymentMethodsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceReconciliationStatusesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceRenameFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceRenameNoOpsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceRenamesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceSourcesTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/LookupServiceTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureAlertTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureFormsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/OrderSourceManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodCorrectionFeatureConfirmationTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodCorrectionFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodCorrectionFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodEditFormFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureAlertTimingTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureCorrectionTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureFailuresTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureFormsTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureStoredOrdersTests.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureTestSupport.swift
  - apps/ios/BuyLedgerTests/Features/Lookups/PaymentMethodManagementFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/More/MoreFeatureEntrySelectionTests.swift
  - apps/ios/BuyLedgerTests/Features/More/MoreFeatureRelaysTests.swift
  - apps/ios/BuyLedgerTests/Features/More/MoreFeatureTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderDraftCustomerTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderDraftPhotosTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderDraftTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderEditCampaignOptionsTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderEditFeatureDeductionTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderEditFeaturePaymentMethodTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderEditOptionsTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrderServiceMergeTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersContainerPlanPresentationTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersFeatureOptionWritesTests.swift
  - apps/ios/BuyLedgerTests/Features/Orders/OrdersPresentationFeatureTransitionTests.swift
  - apps/ios/BuyLedgerTests/Guards/ActionGrouping/ActionGroupingScanner.swift
  - apps/ios/BuyLedgerTests/Guards/ServiceOwnership/ServiceOwnershipModels.swift
  - apps/ios/BuyLedgerTests/Guards/ServiceOwnership/ServiceOwnershipRules.swift
  - apps/ios/BuyLedgerTests/Guards/ServiceOwnership/ServiceOwnershipScanLookupCatalogCasesTests.swift
  - apps/ios/BuyLedgerTests/Guards/ServiceOwnership/ServiceOwnershipScanTests.swift
  - apps/ios/BuyLedgerTests/Guards/ServiceTestValueStrictnessTests.swift
  - apps/ios/BuyLedgerTests/Guards/ToolReadableWidthGuardTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotLookupsTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/SnapshotPaymentMethodManagementTests.swift
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotLookupsTests/lookupManagementPaymentMethodBaseline.1.png
  - apps/ios/BuyLedgerTests/SnapshotTests/__Snapshots__/SnapshotPaymentMethodManagementTests/lookupManagementPaymentMethodBaseline.1.png
  - apps/ios/BuyLedgerTests/Support/RootFeatureTestSupport.swift
  - apps/ios/CLAUDE.md
  - apps/ios/README.md
-->

---
### Requirement: Fee rates migrate into fee entries and seeded lookups

The migration from V17 to V18 SHALL carry every order's card, platform and payment fee rates into fee entries rather than dropping them, and SHALL seed the lookups those entries come from, so that the app is usable with its existing data immediately after the update. It SHALL:

- create the fee items 刷卡手續費 (rate on the foreign card payment, unrounded, applied to new orders, default value taken from the most recent order's card fee rate, or 0 when there is no order), 平台手續費 (rate on the charged amount, rounded up, default value 0, not applied to new orders) and 金流手續費 (rate on the charged amount, unrounded, default value 0, not applied to new orders);
- create an order source record and a payment method record (with no flags set) for every non-empty order source and payment method that orders reference but the lookups no longer hold, so that every configuration below has a record to belong to;
- give every order source that appears on an order the fee 平台手續費 with the platform fee rate of that source's most recent order;
- make every order source accept every payment method that appears together with it on an order, with the fee 金流手續費 at the payment fee rate of that combination's most recent order;
- give every order the entries 刷卡手續費 (origin other), 平台手續費 (origin order source) and 金流手續費 (origin payment method) with its own rates.

A rate of zero SHALL NOT create a fee or an entry, and an empty order source or payment method SHALL NOT create a combination. The most recent order SHALL be the one with the latest order date, and on equal dates the one with the greater identifier, so that the result is deterministic. The V17 to V18 stage SHALL be a custom stage, because it backfills data derived from existing rows, which a lightweight stage cannot do. The V17 to V18 stage SHALL keep the fee rate fields and the cash-on-delivery fields, so that a later stage removes them only after every reader uses fee entries. The backfill SHALL only fill what is empty: fee entries of orders that have none, the configuration of order sources that have none, and missing lookup records, so that running it again on a partly filled store never overwrites what is there. A store created fresh at the target SHALL start with empty fee item and order source configurations.

#### Scenario: Orders and lookups after the migration

- **GIVEN** a V17 store with order A (蝦皮, 信用卡, 2026-05-01, card 0.015, platform 0.05, payment 0.02), order B (蝦皮, 信用卡, 2026-06-01, card 0.015, platform 0.06, payment 0.025), and order C (IG, 銀行轉帳, 2026-06-02, card 0, platform 0, payment 0)
- **WHEN** the store is migrated to V18
- **THEN** the lookups and orders match the table

##### Example: migrated values

| Item | Result |
| --- | --- |
| 刷卡手續費 default value | 0 (order C is the most recent order) |
| 蝦皮 fees | 平台手續費 0.06 (order B) |
| 蝦皮 accepted payment methods | 信用卡 with 金流手續費 0.025 (order B) |
| IG fees | none (rate 0) |
| IG accepted payment methods | 銀行轉帳 with no fees |
| Order A entries | 刷卡手續費 0.015, 平台手續費 0.05, 金流手續費 0.02 |
| Order C entries | none |

#### Scenario: Names used only by orders get records

- **GIVEN** a V17 store whose order D references the order source IG and the payment method 街口支付, while neither is in the lookups
- **WHEN** the store is migrated to V18
- **THEN** the order source lookup contains IG accepting 街口支付, the payment method lookup contains 街口支付 with no flags set, and order D is unchanged apart from its fee entries

#### Scenario: The old fields are kept at V18

- **WHEN** the V17 store of the first scenario is migrated to V18
- **THEN** order A still holds the card fee rate 0.015, the platform fee rate 0.05 and the payment fee rate 0.02 in its fee rate fields, and its fee entries carry the same values

#### Scenario: A fresh store starts without fee configuration

- **WHEN** the app creates a new store at the target
- **THEN** the fee item lookup is empty and no order source has fees or accepted payment methods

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