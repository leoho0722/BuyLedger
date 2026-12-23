# kmp-migration-governance Specification

## Purpose

規範 3.0.0 Kotlin Multiplatform 遷移期間的工作流程：分支與 PR 的走法、TestFlight build 的來源與版本、安裝會改變資料流程的 build 前的裝置備份、舊 store 的唯讀盤點，各階段的進場條件，以及開 PR 前的獨立審查與代選決定的紀錄。不涵蓋 SwiftData 遷移鏈本身的規則 (見 `schema-migration-plan`)，也不涵蓋 CI 的檢查內容 (見 `ci-guardrails`)。

## Requirements

### Requirement: Migration work flows through one feature branch and per-phase branches

All work of the Kotlin Multiplatform migration SHALL land on the feature branch `features/kmp-3.0.0`, which is created from `main`. Each migration phase SHALL use one phase branch named `kmp/phase-<n>-<name>`. Each completed change SHALL be merged into the feature branch through its own pull request, opened from the branch on which the change was implemented. The feature branch SHALL be merged into `main` only when 3.0.0 is released. Fixes made on `main` during the migration SHALL be merged into the feature branch before the next pull request of an active phase branch.

The branch on which a change starts SHALL depend on the pull request of the previous change:

- When that pull request has merged, the first change of a phase SHALL create its phase branch from the current tip of the feature branch, and a later change of the phase SHALL continue on the phase branch after merging the feature branch into it.
- When that pull request is still open and its checks have passed, the next change SHALL NOT wait for the merge. It SHALL start on a branch created from the tip of the branch of that pull request: the phase branch of the new phase when the change opens a phase, and a branch named `<phase branch>-<two-digit change number>` otherwise. Its own pull request SHALL also target `features/kmp-3.0.0` and SHALL name the pull request that must merge first. The independent review of its diff SHALL compare against the tip of the branch from which it was created, so that the previous change is not reviewed twice.

A pull request SHALL merge into the feature branch only when merging the current tip of the feature branch into its commit leaves the file tree of that commit unchanged, because its checks have then run on the combined content. When the file tree would change, the branch SHALL first merge the feature branch and its checks SHALL pass again on the new commit. This applies to every pull request of the migration, whether or not it was created from another one.

A phase branch SHALL be deleted after the last change of its phase has merged, and a branch named `<phase branch>-<two-digit change number>` SHALL be deleted after its own pull request has merged.

A precondition that only requires an earlier change to be merged SHALL count as met while the pull request of that change is open, its checks have passed and its archive is part of that pull request. The entry gate of a phase, an installed build, an observation period and a confirmation by the user SHALL still be waited for.

#### Scenario: A change of a phase is completed

- **WHEN** a migration change passes its acceptance tasks on its phase branch
- **THEN** a pull request from that phase branch into `features/kmp-3.0.0` carries the change, and no pull request from a phase branch targets `main`

#### Scenario: The next change of the same phase starts

- **WHEN** the next change of a phase starts after the previous change of that phase has merged
- **THEN** it continues on the same phase branch, and the phase branch is deleted only after the last change of the phase has merged

##### Example: phase branch names

| Phase | Branch |
| ----- | ------ |
| 0 | kmp/phase-0-baseline |
| 1 | kmp/phase-1-shared-foundation |
| 2 | kmp/phase-2-shadow |
| 3 | kmp/phase-3-primary-switch |
| 4 | kmp/phase-4-shared-presentation |
| 5 | kmp/phase-5-android |
| 6 | kmp/phase-6-finalize |

#### Scenario: The previous pull request is still open

- **GIVEN** the pull request of `kmp/phase-0-baseline` is open and its checks have passed
- **WHEN** the first change of Phase 1 is ready to start
- **THEN** `kmp/phase-1-shared-foundation` is created from the tip of `kmp/phase-0-baseline`, and the later pull request of that change names the open pull request as the one to merge first

#### Scenario: The next change of a phase starts while the previous one is open

- **GIVEN** the pull request of `02-kmp-shared-skeleton` from `kmp/phase-1-shared-foundation` is open, its checks have passed and it contains the archive of the change
- **WHEN** `03-swift-export-interop-spike`, whose first task requires `02-kmp-shared-skeleton` to be merged, is ready to start
- **THEN** it starts on `kmp/phase-1-shared-foundation-03` created from the tip of `kmp/phase-1-shared-foundation`, its diff is reviewed against that tip, and the branch is deleted after its own pull request has merged

#### Scenario: The next phase has an unmet entry gate

- **GIVEN** the pull request of `13-finalize-ios-3-0-0` is open and its checks have passed
- **WHEN** the Android foundation change is ready to start
- **THEN** it waits, because the entry gate of Phase 5 requires that change to be merged

#### Scenario: A fix is needed on main during the migration

- **WHEN** a fix is merged into `main` while the migration is in progress
- **THEN** `main` is merged into `features/kmp-3.0.0`, and an active phase branch merges the feature branch before opening its next pull request


<!-- @trace
source: 04-kmp-domain-parity
updated: 2026-12-23
code:
  - shared/README.md
  - CLAUDE.md
-->

---
### Requirement: Distributed builds come only from the feature branch

Every iOS build uploaded to TestFlight during the migration SHALL be built from a commit on `features/kmp-3.0.0` that already contains the merged pull request of the change it ships, and SHALL NOT be built from a phase branch or from `main`. The only exception is the renewal of a rollback target, which is built from a commit that differs from the tagged commit of that build in the build number only (see "Every rollback target build stays installable"). `main` SHALL NOT produce a TestFlight build while the migration is in progress. Every commit SHALL reach the feature branch through a pull request, including version changes, archive commits and merges from `main`, so that continuous integration has run on every commit that a build can come from. Each uploaded build SHALL be tagged on that commit as `ios-v<marketing version>-b<build number>`. The marketing version SHALL identify the phase: 2.6.0 after Phase 1, 2.7.0 after Phase 2, 2.8.0 after Phase 3, and 3.0.0 from Phase 4 onwards including the App Store release. Phase 0 SHALL NOT produce a build of its own; its production changes ship in the Phase 1 build. While the feature branch contains a behavior that a later change of the same phase completes, no build SHALL be uploaded from it: from the merge of `06-legacy-store-import` until the merge of `07-shadow-dual-write`, a fix for the build in use waits for the next complete build. Renewing a rollback target is still allowed during that time, because it is not built from the feature branch.

#### Scenario: Shipping the build of a phase

- **WHEN** the last change of Phase 2 has merged into the feature branch
- **THEN** the TestFlight build is archived from the feature branch with marketing version 2.7.0, and the commit carries a tag such as `ios-v2.7.0-b430`

#### Scenario: Phase 0 completes

- **WHEN** Phase 0 completes
- **THEN** no TestFlight build is uploaded for it, and its formula rounding changes reach the device in the 2.6.0 build

#### Scenario: A fix is needed while a behavior is incomplete

- **GIVEN** `06-legacy-store-import` has merged into the feature branch and `07-shadow-dual-write` has not
- **WHEN** a problem is found in the 2.6.0 build that is in use
- **THEN** no build is uploaded until `07-shadow-dual-write` has merged; the fix ships in the 2.7.0 build, and if the problem blocks daily use the device returns to the rollback target

#### Scenario: A fix merged into main during the migration

- **WHEN** a fix is merged into `main` while the migration is in progress
- **THEN** no TestFlight build is archived from `main`, and the fix reaches the device only through a build of the feature branch after `main` has been merged into it through a pull request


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

---
### Requirement: A device backup precedes every build that changes the data flow

Before a build that changes how data is imported, mirrored, written or written back is installed on the device holding the production data, an unencrypted Finder backup of that device SHALL be made, the store files SHALL be extracted from the backup through its `Manifest.db` into a directory outside the repository, and the extracted store SHALL be opened read-only to confirm that it contains data. Once the shared database has become the primary store, the check SHALL also extract the directory of the shared database, including its photo files, and the migration state file, SHALL open the shared database read-only to confirm that it contains orders, and SHALL confirm that the state file names the shared database as the primary store. A build that only changes the precision of newly computed or newly entered values, without changing the schema or the import, mirroring or write-back paths, such as 2.6.0, SHALL NOT require this backup. The backup and extracted files SHALL NOT be committed or uploaded anywhere. Downloading the application container through Xcode SHALL NOT be relied on, because a TestFlight installation lacks the development entitlement that container download requires. The steps that restore an extracted store SHALL be documented, and SHALL be rehearsed once in Phase 0 by placing an extracted store into a simulator installation of the same build and confirming that the app opens and shows the data.

#### Scenario: Installing the 2.6.0 build

- **WHEN** the 2.6.0 build, whose only data-related changes are the rounding of newly merged and newly entered fee rates and the conversion of new quotes, is about to be installed
- **THEN** no device backup is required before installing it

#### Scenario: Installing the first shadow-phase build

- **WHEN** the first Phase 2 build is about to be installed from TestFlight
- **THEN** a Finder backup exists from that day, `BuyLedger.store`, with its `-wal` and `-shm` files when the backup contains them, has been extracted from it, and opening the extracted store read-only shows a non-zero number of orders

#### Scenario: Checking a backup after the switch

- **GIVEN** the shared database has become the primary store on the device
- **WHEN** a Finder backup is checked
- **THEN** `BuyLedger-shared/` and `BuyLedger-migration-state.json` are extracted in addition to `BuyLedger.store`, the shared database opens read-only with a non-zero number of orders, and the state file names the shared database as the primary store

#### Scenario: A build that does not change the data flow

- **WHEN** a build only changes presentation code and none of import, mirroring, writing or write-back
- **THEN** the backup step is not required before installing it

#### Scenario: Rehearsing the restore

- **GIVEN** a store extracted from a Finder backup in Phase 0
- **WHEN** it is placed into the application data of a simulator installation of 2.5.0 (422) and the app is launched
- **THEN** the app opens without the persistence failure screen and its order list shows the orders of the extracted store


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

---
### Requirement: The legacy store audit reads only a backup copy and reports no personal content

The legacy store audit tool SHALL open the store it is given in read-only mode, SHALL refuse to run against a path inside an application data container, and SHALL report only aggregate facts: row counts per entity, the number of duplicated identifiers, the number of duplicated lookup names (exact and case-insensitive), the number of blank identifiers and blank lookup names, the number of names that look the same but are stored in different Unicode forms, the number of groups of orders and of campaigns that share a date or that share a millisecond but not a date, the number of stored raw values that map to no current enumeration case, the SQLite storage types of decimal and embedded-array columns, the distribution of decimal places in amounts and fee rates together with the number of fee rates that have five to fourteen decimal places and the number that have fifteen or more, and the number, total bytes and largest size of stored photos together with the largest number and the largest total bytes of the photos of one order. A fact that cannot be computed from the copy without running the app, or whose query fails, SHALL be reported as not computable rather than omitted, and the tool SHALL exit with a non-zero status when a query failed. It SHALL refuse a store that is damaged or whose schema is older than V19. It SHALL NOT print customer names, notes, photo data or any other order content.

#### Scenario: Auditing an extracted copy

- **WHEN** the audit runs against a store copied out of a Finder backup
- **THEN** it prints the aggregate report and exits with status 0 without modifying the copy

#### Scenario: Fee rates from the lookup form and from an old merge

- **GIVEN** a store copy with one fee rate of `0.03666` and one of 38 decimal places
- **WHEN** the audit runs
- **THEN** it reports one fee rate with five to fourteen decimal places and one with fifteen or more

#### Scenario: A query fails

- **GIVEN** a store copy whose order table lacks the column of the item cost
- **WHEN** the audit runs
- **THEN** the storage type of the item cost is reported as not computable, the other facts are still printed, and the tool exits with a non-zero status

#### Scenario: Pointed at a live container

- **WHEN** the audit is given a path containing `/Containers/Data/Application/`
- **THEN** it exits with a non-zero status before opening the store

#### Scenario: Report excludes personal content

- **WHEN** the audit runs against a test store whose orders carry a known customer name and note
- **THEN** neither the customer name nor the note appears anywhere in its output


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

---
### Requirement: Each phase starts only after its entry gate is met

A migration phase SHALL NOT start until its entry gate holds, and the change that opens the phase SHALL verify the gate in its first task and record the evidence. The gates are:

- Phase 2 starts after the Phase 1 build has been used without a rollback and the interoperability findings of the Swift Export spike are recorded.
- Phase 3 starts after the shadow-phase build has been used for at least two weeks, at least one complete purchasing cycle (open a campaign, take orders, reconcile) has been recorded on it, and every verification run reported zero mismatches or every mismatch has a recorded cause and fix.
- Phase 4 starts after the Phase 3 build has been used for at least two weeks without a rollback; the Swift Export spike findings cover exceptions, cancellation, `suspend` members implemented in Swift, sink callbacks, `StateFlow` export, the transfer of binary content, and the use from Swift of interfaces and types that another shared module than the bridge declares; the formula reconciliation, which computes the device's own data with both the Swift and the Kotlin formulas, has reported zero mismatches; and the LeoKit release that Phase 4 adopts is published with the dark appearance and Dynamic Type support the plan requires.
- Phase 6 starts after at least two TestFlight builds spanning at least two weeks since the primary-store switch required no rollback; the build that contains the last Phase 4 change has completed one full purchasing cycle (open a campaign, take orders, reconcile) that includes order photos and an order merge, with every daily comparison during that cycle reporting no mismatch, and no minimum number of days applies to that build; and a device backup was made after the last of these builds was installed.
- Phase 5 starts after the Phase 6 change `13-finalize-ios-3-0-0` has merged and been archived, so that the shared interfaces Android binds no longer change while TCA and shared stores coexist; Phase 5 does not gate Phase 6.

A change whose design depends on an interoperability finding SHALL, in its first task, compare that finding with its design and SHALL be updated through an ingest before implementation when they disagree.

#### Scenario: Opening Phase 3 too early

- **WHEN** the primary-store switch change starts and the shadow-phase build has been used for nine days
- **THEN** the first task records the gate as unmet and the change does not proceed

#### Scenario: Starting Android before the iOS release change

- **WHEN** the Android foundation change is about to start while `13-finalize-ios-3-0-0` is still open
- **THEN** the first task records the Phase 5 gate as unmet and the change does not proceed

#### Scenario: A finding contradicts a later design

- **WHEN** the Swift Export spike recorded that Swift cannot implement a Kotlin `suspend` member, and a later change's design assumes it can
- **THEN** that change's first task records the disagreement and the change is updated through an ingest before any implementation task starts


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

---
### Requirement: Every migration change states the data-safety condition of its phase

The proposal of every migration change SHALL state what keeps the existing data safe while the change is installed, and how the user returns to the previous state if the change has to be rolled back.

#### Scenario: Reviewing a migration proposal

- **WHEN** a reviewer reads the proposal of any migration change
- **THEN** it names the data-safety condition and the rollback path, or states that the change does not touch production data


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

---
### Requirement: The upload script enforces where a build comes from

While the migration is in progress, the iOS upload script SHALL refuse to archive when the current branch is not `features/kmp-3.0.0` or its `HEAD` is not the tip of that branch on the remote, and SHALL refuse to archive when any tracked build input, including everything under `shared/`, differs from `HEAD`. When it is asked to renew a rollback target, it SHALL accept any branch, SHALL require the tag of the build to renew, and SHALL refuse to archive unless `HEAD` differs from that tag in the build number of the Xcode project only. Before an upload it SHALL fetch the tags of the remote, SHALL stop when they cannot be fetched, and SHALL refuse a build number that is not greater than the highest build number among all build tags. After a successful upload it SHALL print the tag `ios-v<marketing version>-b<build number>` that is to be created on `HEAD`, instead of warning that the commit carries no version tag.

#### Scenario: Uploading from a phase branch

- **WHEN** the upload script runs while `kmp/phase-2-shadow` is checked out
- **THEN** it exits with a non-zero status before archiving and names the expected branch

#### Scenario: Uncommitted shared code

- **GIVEN** a file under `shared/` has an uncommitted change
- **WHEN** the upload script runs on `features/kmp-3.0.0`
- **THEN** it exits with a non-zero status before archiving and lists the changed path

#### Scenario: Local commits that have not been merged through a pull request

- **GIVEN** the local `features/kmp-3.0.0` has a commit that the remote branch does not have
- **WHEN** the upload script runs on that branch
- **THEN** it exits with a non-zero status before archiving and says that the local branch differs from the remote

#### Scenario: Renewing a rollback target

- **GIVEN** `ios-v2.7.0-b430` is about to expire and a branch from that tag changes only the build number to 441
- **WHEN** the upload script runs on that branch with the renewal of `ios-v2.7.0-b430` requested
- **THEN** it passes the branch check, and after the upload it prints the tag `ios-v2.7.0-b441`

#### Scenario: Renewing with other changes

- **GIVEN** a branch from `ios-v2.7.0-b430` changes the build number and one source file
- **WHEN** the upload script runs on that branch with the renewal of `ios-v2.7.0-b430` requested
- **THEN** it exits with a non-zero status before archiving and lists the changed file

#### Scenario: A build number that a renewal already used

- **GIVEN** the tag `ios-v2.7.0-b441` exists and the Xcode project on `features/kmp-3.0.0` has the build number 441
- **WHEN** the upload script runs on that branch
- **THEN** it exits with a non-zero status before archiving and names 442 as the next build number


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

---
### Requirement: Every rollback target build stays installable

Each build that a migration change names as its rollback target SHALL have its upload date and its TestFlight expiry date, ninety days after upload, recorded in the change that relies on it. Before a phase starts and before its gate is evaluated, every rollback target that the phase relies on SHALL be checked, and a target that would expire before the end of the planned observation period SHALL be renewed before it expires by uploading it again from a short-lived branch that is created from its tag and changes only the build number. The build number of every upload, renewal or not, SHALL be one more than the highest build number among all build tags. After the switch to the shared database, 2.7.0 SHALL be the only version from before the switch that serves as a rollback target: when the change that performs the switch closes, every TestFlight build of version 2.6.0 or earlier SHALL be expired in App Store Connect, because those builds ignore the migration state, and anything written with them would be deleted by the next landing or alignment that takes the shared database as the source.

#### Scenario: A rollback target is about to expire

- **GIVEN** the rollback target of Phase 4 was uploaded 70 days ago and Phase 4 is planned to need at least 30 more days
- **WHEN** the Phase 4 gate is evaluated
- **THEN** the build is uploaded again from its tag with only a new build number, and the new build and its expiry date are recorded before the phase continues

#### Scenario: Closing the switch to the shared database

- **WHEN** the change that makes the shared database the primary store closes
- **THEN** no build of version 2.6.0 or earlier can be installed from TestFlight, and an unexpired 2.7.0 build is available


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

---
### Requirement: Each phase closes in a fixed order

The change that closes a phase with a build SHALL proceed in this order: its pull request carries the implementation together with the version and build number change; the pull request merges into the feature branch; the build is archived from the feature branch and tagged; the user confirms the build on the device that holds the production data; only then is the change archived, on a short-lived branch from the feature branch merged through its own pull request. A fix to a build that has already shipped SHALL be made on a branch named `kmp/phase-<n>-fix-<m>` created from the feature branch, and SHALL increment only the build number.

#### Scenario: The device check of a phase build fails

- **GIVEN** the Phase 2 build has been uploaded and tagged, and the change that closes Phase 2 is not yet archived
- **WHEN** the user reports a problem on the device
- **THEN** the fix is made on `kmp/phase-2-fix-1`, the next build keeps version 2.7.0 with a higher build number, and the change is archived only after the fixed build is confirmed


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

---
### Requirement: Every pull request of a phase branch is reviewed independently before it opens

Before a pull request from a phase branch or a phase fix branch is opened, whichever branch it targets, its complete diff SHALL be reviewed with `/code-review` by a subagent that took no part in the implementation. When the diff touches the architecture, a second subagent, `fable-arch-reviewer`, SHALL also review it independently. A diff touches the architecture when it adds or changes a module or its dependency direction, an interface or type shared across modules or platforms, the flow or ownership of stored data or screen state, or a file format that more than one platform reads. The change SHALL record which reviewers ran, every finding, and whether each finding was fixed or declined with the reason. Findings accepted as required SHALL be fixed and the affected tests SHALL pass again before the pull request opens. When the architecture review does not apply, the change SHALL record why.

#### Scenario: A diff that changes a shared interface

- **WHEN** a phase branch is ready for its pull request and its diff changes an interface that both platforms use
- **THEN** both the `/code-review` subagent and the `fable-arch-reviewer` subagent have reported before the pull request opens, and the change records each finding and its outcome

#### Scenario: A diff without architectural impact

- **WHEN** a phase fix branch only corrects a displayed text
- **THEN** the `/code-review` subagent has reported before the pull request opens, and the change records why no architecture review was needed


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

---
### Requirement: Decisions made on the user's behalf are recorded for later review

Implementation, testing and verification of a migration change SHALL proceed without asking the user, except for decisions reserved for the user: financial formulas, the handling of existing user data that would change or remove it, new external services or accounts, actions on the user's devices that cannot be automated, uploading a build to TestFlight or expiring one, and merging a pull request into `main`. Once the required reviews have passed and the affected tests pass, the commits, the push and the pull request of a change SHALL be made without asking the user.

A pull request into `features/kmp-3.0.0` that the agent carrying out the migration opened SHALL be merged by that agent without asking the user once all of the following hold:

- An independent review has covered its complete diff, and every finding accepted as required is fixed. This includes a pull request that only archives a change or merges `main`.
- The commit to merge is the reviewed commit, or adds to it nothing but fixes for the findings of that review, the task list and `decisions.md` of the change, the output of `spectra archive`, the marketing version and build number, and a merge of the feature branch or of the branch of the pull request that merges first. A fix that changes code, a spec or a rule is checked once more by a reviewer who did not write it, limited to the difference that the fix makes. That check ends the review when it finds nothing that must be fixed, and suggestions that remain move to a later change; when a second check of the same pull request still finds something that must be fixed, the user decides how to continue. Any other change, including how a conflict in that merge was resolved, is reviewed before the pull request merges.
- Every check of the commit to merge has completed successfully; only a job that the workflow skips by its own condition may be skipped. A commit for which no check has been reported does not meet this condition.
- Every pull request that its description names as the one to merge first has merged, and merging the current tip of the feature branch into the commit to merge leaves its file tree unchanged, as "Migration work flows through one feature branch and per-phase branches" requires.
- The feature branch accepts merges. It does not while the release steps of a change have frozen it.

It SHALL be merged with a merge commit and only at the commit for which these conditions were checked. The pull request of a change whose behavior a later change of the same phase completes SHALL stay open until the pull request of that later change meets every condition except that the earlier one has merged. Both SHALL then merge in order, so that a fix can still ship from the feature branch in the meantime. Any other pull request SHALL NOT be merged without the user.

Every decision made on the user's behalf during a change SHALL be recorded in `decisions.md` of that change when it is made, with the item, the decision, the reason, the alternatives that were considered together with whether a better approach exists and why it was not taken, and the evidence that the result works. The final report of the change SHALL point to that file.

#### Scenario: Reviewing the decisions of a change

- **WHEN** the user reviews a migration change after its implementation
- **THEN** `decisions.md` of that change lists every decision made on the user's behalf with its reason, the alternatives and the evidence, and no such decision is found only in the conversation

#### Scenario: A decision that changes a financial formula

- **WHEN** an implementation problem can only be solved by changing a financial formula
- **THEN** the work on that formula stops and the user is asked before anything is changed, while independent tasks continue

#### Scenario: A stacked pull request is ready to merge

- **GIVEN** the later of two pull requests into `features/kmp-3.0.0` was created from the tip of the earlier one, and it meets every condition except that the earlier one has merged
- **WHEN** the earlier one has merged and merging the feature branch into the commit of the later one leaves its file tree unchanged
- **THEN** the later one is merged at its reviewed and checked commit with a merge commit, without asking the user

#### Scenario: The feature branch gained content that a pull request does not contain

- **GIVEN** the checks of a pull request have passed, and a fix that its branch does not contain has merged into the feature branch since
- **WHEN** the pull request is about to merge
- **THEN** its branch first merges the feature branch, and it merges only after its checks have passed on that new commit

#### Scenario: No check has been reported yet

- **WHEN** a commit has just been pushed to a pull request and no check has been reported for it
- **THEN** the pull request is not merged

#### Scenario: A change that leaves a behavior incomplete

- **WHEN** the pull request of `06-legacy-store-import` meets the conditions and `07-shadow-dual-write` is not finished
- **THEN** it stays open and `07-shadow-dual-write` continues on a branch created from it, and both merge in order once the later one meets every condition except that the earlier one has merged

#### Scenario: A required fix rewrites a rule

- **GIVEN** a review required a change to a spec, and the fix has been committed
- **WHEN** the pull request meets every other condition
- **THEN** it merges only after a reviewer who did not write the fix has checked the difference that the fix makes

#### Scenario: A pull request into main is ready to merge

- **WHEN** the reviews and the checks of a migration pull request into `main` have passed
- **THEN** it stays open until the user decides to merge it

#### Scenario: A second recheck still finds required fixes

- **GIVEN** the fixes of a review were rechecked twice, and the second recheck found another problem that must be fixed
- **WHEN** the pull request meets every other condition
- **THEN** it is not merged and no third round starts until the user decides how to continue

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