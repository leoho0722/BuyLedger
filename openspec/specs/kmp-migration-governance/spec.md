# kmp-migration-governance Specification

## Purpose

規範 3.0.0 Kotlin Multiplatform 遷移期間的工作流程：分支與 PR 的走法、TestFlight build 的來源與版本、安裝會改變資料流程的 build 前的裝置備份、舊 store 的唯讀盤點，各階段的進場條件，以及開 PR 前的獨立審查與代選決定的紀錄。不涵蓋 SwiftData 遷移鏈本身的規則 (見 `schema-migration-plan`)，也不涵蓋 CI 的檢查內容 (見 `ci-guardrails`)。

## Requirements

### Requirement: Migration work flows through one feature branch and per-phase branches

All work of the Kotlin Multiplatform migration SHALL land on the feature branch `features/kmp-3.0.0`, which is created from `main`, until that branch merges into `main`. Each migration phase SHALL use one phase branch named `kmp/phase-<n>-<name>`. Each completed change SHALL be merged through its own pull request, opened from the branch on which the change was implemented. The changes of Phase 5 are the exception: they SHALL be merged through two pull requests that are divided by what they change. The first one, from a branch named `kmp/phase-5-shared`, contains their changes to the shared modules and to the iOS app together with the build number of the next iOS build, because that build contains them; the second one, from the phase branch, adds the Android app and names the first one as the pull request that must merge first. The iOS build MAY be made as soon as the first one has merged: the rules for changes that share one build or that complete each other's behavior do not apply to these two pull requests. `kmp/phase-5-shared` is treated as a phase branch, so its complete diff is reviewed before its pull request opens and it is deleted after that pull request has merged. Both pull requests SHALL merge before the feature branch merges into `main`; when the second one would delay the submission of iOS 3.0.0, the developer decides whether it targets `main` instead. The feature branch SHALL be merged into `main` with a merge commit only after the release conditions of the iOS 3.0.0 build hold, SHALL be frozen from the tag of the first TestFlight build that contains the Phase 6 change until that merge, and SHALL be deleted after that merge. While it is frozen it SHALL accept only a fix from a branch named `kmp/phase-6-fix-<m>` for a problem found in that build, a change that the developer decides on before the submission, such as the production host name, the version of the build tools or the changes that Phase 5 makes to the shared modules and to the iOS app, and a change that touches no build input of the iOS app, such as the Android app, documentation, specifications, tests, workflow files and the archive of a completed change. The build inputs of the iOS app are the files that the upload script checks, except Markdown files. A merge that changes one of them requires a new build, and the freeze starts again from the tag of that build; any other merge needs no new build. Fixes made on `main` during the migration SHALL be merged into the feature branch before the next pull request of an active phase branch, except during that freeze.

The target branch of a pull request SHALL be `features/kmp-3.0.0` until that branch merges into `main`, and `main` afterwards. The branch on which a change starts SHALL depend on the pull request of the previous change:

- When that pull request has merged, the first change of a phase SHALL create its phase branch from the current tip of the target branch, and a later change of the phase SHALL continue on the phase branch after merging the target branch into it.
- When that pull request is still open and its checks have passed, the next change SHALL NOT wait for the merge. It SHALL start on a branch created from the tip of the branch of that pull request: the phase branch of the new phase when the change opens a phase, and a branch named `<phase branch>-<two-digit change number>` otherwise. Its own pull request SHALL target the same branch as the open one and SHALL name the pull request that must merge first. The independent review of its diff SHALL compare against the tip of the branch from which it was created, so that the previous change is not reviewed twice.

A pull request SHALL merge into the target branch only when merging the current tip of the target branch into its commit leaves the file tree of that commit unchanged, because its checks have then run on the combined content. When the file tree would change, the branch SHALL first merge the target branch and its checks SHALL pass again on the new commit. This applies to every pull request of the migration, whether or not it was created from another one, except the pull requests that merge `features/kmp-3.0.0` or `release/ios-3.0` into `main`: these branches SHALL NOT merge `main`, because their builds would then contain changes that were not verified on TestFlight.

A phase branch SHALL be deleted after the last change of its phase has merged, and a branch named `<phase branch>-<two-digit change number>` SHALL be deleted after its own pull request has merged.

A precondition that only requires an earlier change to be merged SHALL count as met while the pull request of that change is open, its checks have passed and its archive is part of that pull request. The entry gate of a phase, an installed build, an observation period and a confirmation by the user SHALL still be waited for before the change starts, except for the changes that "Each phase starts only after its entry gate is met" allows to be developed ahead. For those changes these conditions SHALL be waited for before their pull requests merge, and an earlier change whose archive waits for a confirmation on the device SHALL count as met once its pull request is open and its checks have passed.

#### Scenario: A change of a phase is completed

- **WHEN** a migration change passes its acceptance tasks on its phase branch before the feature branch merges into `main`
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
- **THEN** it starts on `kmp/phase-5-android`, created from the tip of `kmp/phase-6-finalize`, and its own pull request does not merge before the entry gate of Phase 5 holds

#### Scenario: A change is developed ahead of its gate

- **GIVEN** the pull request of `07-shadow-dual-write` is open and its checks have passed, and the shadow-phase build has not completed a purchasing cycle
- **WHEN** `08-primary-store-switch` is ready to start
- **THEN** it starts on `kmp/phase-3-primary-switch` created from the tip of `kmp/phase-2-shadow`, its implementation, tests and review proceed, and its own pull request does not merge before the gate of Phase 3 holds

#### Scenario: A fix is needed on main during the migration

- **WHEN** a fix is merged into `main` while the migration is in progress and the feature branch is not frozen
- **THEN** `main` is merged into `features/kmp-3.0.0`, and an active phase branch merges the feature branch before opening its next pull request

#### Scenario: The feature branch is frozen before it merges

- **GIVEN** the last TestFlight build of the feature branch has been tagged
- **WHEN** a fix is merged into `main` before the feature branch merges into `main`
- **THEN** the fix is not merged into the feature branch, and the feature branch merges into `main` without a build input of the iOS app that differs from the tagged build

#### Scenario: The developer chooses a domain after the first frozen build

- **GIVEN** the first TestFlight build that contains the Phase 6 change has been tagged with the default host name
- **WHEN** the developer chooses a domain of their own for production
- **THEN** the change that adds the domain merges into the frozen feature branch, a new build that contains the chosen host name is uploaded and tagged, and the freeze starts again from that tag

#### Scenario: The Android app merges after the iOS build was tagged

- **GIVEN** build 430 contains the changes that Phase 5 makes to the shared modules and to the iOS app, and the feature branch is frozen from its tag
- **WHEN** the pull request that adds the Android app meets every merge condition and changes no build input of the iOS app
- **THEN** it merges into the feature branch, no new iOS build is made, and the freeze still counts from the tag of build 430

#### Scenario: Android work continues after the feature branch merged

- **GIVEN** `features/kmp-3.0.0` has merged into `main` and been deleted
- **WHEN** further work on the Android app starts
- **THEN** it is made on a branch of Phase 5 created from `main`, and its pull request targets `main`

---
### Requirement: Distributed builds come only from the feature branch

Until the feature branch merges into `main`, every iOS build uploaded to TestFlight during the migration SHALL be built from a commit on `features/kmp-3.0.0` that already contains the merged pull request of the change it ships, and SHALL NOT be built from a phase branch or from `main`. The only exception, before and after that merge, is the renewal of a rollback target, which is built from a commit that differs from the tagged commit of that build in the build number only (see "Every rollback target build stays installable"). When the feature branch merges into `main`, the branch `release/ios-3.0` SHALL be created from the tag of the last build of the feature branch, and every later iOS build of version 3.0.x, including a build that fixes a rejected submission, SHALL be built only from `release/ios-3.0`; `main` SHALL NOT produce an iOS build until a later change schedules the next iOS version and names the branch it ships from. A fix on `release/ios-3.0` SHALL reach that branch through a pull request, and the branch SHALL be merged back into `main` through a pull request after the fixed build has been released. Every commit SHALL reach the feature branch and the release branch through a pull request, including version changes, archive commits and merges from `main`, so that continuous integration has run on every commit that a build can come from. Each uploaded build SHALL be tagged on that commit as `ios-v<marketing version>-b<build number>`. The tag `ios-v3.0.0` SHALL be created only after App Review has approved the submission, on the commit of the build that is released. The marketing version SHALL identify the phase: 2.6.0 after Phase 1, 2.7.0 after Phase 2, 2.8.0 after Phase 3, and 3.0.0 from Phase 4 onwards including the App Store release. Phase 0 SHALL NOT produce a build of its own; its production changes ship in the Phase 1 build.

#### Scenario: Shipping the build of a phase

- **WHEN** the last change of Phase 2 has merged into the feature branch
- **THEN** the TestFlight build is archived from the feature branch with marketing version 2.7.0, and the commit carries a tag such as `ios-v2.7.0-b430`

#### Scenario: Phase 0 completes

- **WHEN** Phase 0 completes
- **THEN** no TestFlight build is uploaded for it, and its formula rounding changes reach the device in the 2.6.0 build

#### Scenario: A fix merged into main during the migration

- **WHEN** a fix is merged into `main` before the feature branch merges into `main`
- **THEN** no TestFlight build is archived from `main`, and the fix reaches the device only through a build of the feature branch after `main` has been merged into it through a pull request

#### Scenario: App Review rejects the build

- **GIVEN** the build tagged `ios-v3.0.0-b460` was rejected, the rejection requires a code change, and `main` already contains shared changes that merged after `release/ios-3.0` was created
- **WHEN** the fix is prepared
- **THEN** it is merged into `release/ios-3.0`, build 461 is archived from that branch and contains none of those later changes, and `ios-v3.0.0` is not created before that submission is approved

#### Scenario: App Review approves the build

- **WHEN** the submission of the build tagged `ios-v3.0.0-b460` is approved and released
- **THEN** `ios-v3.0.0` is created on the commit that carries `ios-v3.0.0-b460`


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

A migration phase SHALL start when the pull request of the change that opens it merges into the feature branch, and that pull request SHALL NOT merge until the entry gate of the phase holds. The change that opens the phase SHALL verify the gate and record the evidence before that merge.

The changes of Phase 3 and of every later phase MAY be implemented, tested and reviewed on their own branches before the gate of their phase holds, and such a branch is created from the tip of the branch of the change it follows. Until the gate holds, their pull requests SHALL NOT merge into the feature branch, and no build that contains them SHALL be uploaded to TestFlight or installed on a device that holds the user's records. When the use of an installed build finds a problem in an earlier change, the fix SHALL be merged into every branch that was created on top of that change, and the tests that the fix affects SHALL pass again on each of them before its pull request merges. When the fix changes a requirement that the delta spec of a later change also contains, including a parked change, that copy SHALL be updated before the later change merges, because archiving it would restore the earlier text. When the fix produces a new build of the rollback target, a later change SHALL repeat its rollback rehearsal with the tag of that build before it merges.

An Android change that is developed ahead SHALL NOT reach an iOS build before the gate of Phase 5 holds. Its records SHALL list every change that it makes to the behaviour of the iOS app, and the iOS tests that these changes affect SHALL pass before its pull request merges. Before that pull request opens, its branch SHALL merge the feature branch that contains the finished Phase 6 change, adopt every change that the merge brings to the shared interfaces, and pass its tests again.

The changes of Phase 2 SHALL NOT start their implementation until the gate of their phase holds, and the change that opens it SHALL verify the gate in its first task. The gates are:

- Phase 2 starts after the Phase 1 build has been used without a rollback and the interoperability findings of the Swift Export spike are recorded.
- Phase 3 starts after the shadow-phase build, on the device that holds the user's records, has completed one full purchasing cycle (open a campaign, take orders, reconcile) that includes adding and replacing an order photo, editing an order, changing the status of an order, merging orders and deleting an order; a comparison that ran after the last of these operations reported that both databases are equal; and every verification run reported zero mismatches or every mismatch has a recorded cause and fix. No minimum number of days applies.
- Phase 4 starts after the Phase 3 build, on the device that holds the user's records, has been used without a rollback and has completed the purchasing cycle that the gate of Phase 3 describes, including every operation it lists; a comparison that ran after the last of these operations reported that both databases are equal; every verification run reported zero mismatches or every mismatch has a recorded cause and fix; the Swift Export spike findings cover exceptions, cancellation, `suspend` members implemented in Swift, sink callbacks, `StateFlow` export, the transfer of binary content, and the use from Swift of interfaces and types that another shared module than the bridge declares; the formula reconciliation, which computes the device's own data with both the Swift and the Kotlin formulas, has reported zero mismatches; and the LeoKit release that Phase 4 adopts is published with the dark appearance and Dynamic Type support the plan requires. No minimum number of days applies.
- Phase 6 starts after at least two TestFlight builds spanning at least two weeks since the primary-store switch required no rollback; the build that contains the last Phase 4 change has completed one full purchasing cycle (open a campaign, take orders, reconcile) that includes order photos and an order merge, with every daily comparison during that cycle reporting no mismatch, and no minimum number of days applies to that build; and a device backup was made after the last of these builds was installed.
- Phase 5 starts after the pull request of the Phase 6 change `13-finalize-ios-3-0-0` has merged into the feature branch, so that the shared interfaces Android binds contain that change, and after the user has confirmed the first build that contains it on the device that holds the user's records. The changes that Phase 5 makes to the shared modules and to the iOS app SHALL ship in the iOS 3.0.0 build: a new build SHALL be made after they merge, and the full purchasing cycle that precedes the submission to the App Store SHALL be completed on that build or on a later one. When a build that is made after that cycle changes how records are written, how amounts are computed or how the database is opened, the developer decides which part of the cycle is repeated on it before the submission. The rest of Phase 5, including the device confirmation and the store release of the Android app, SHALL NOT delay the submission of iOS 3.0.0.

A change whose design depends on an interoperability finding SHALL, in its first task, compare that finding with its design and SHALL be updated through an ingest before implementation when they disagree.

#### Scenario: Opening Phase 3 too early

- **GIVEN** the implementation of the primary-store switch change is reviewed and its checks have passed
- **WHEN** the shadow-phase build has been used for three weeks without a mismatch, and no orders have been merged on it
- **THEN** the gate is recorded as unmet, the pull request stays open, and no build that contains the change is uploaded

#### Scenario: The shadow phase covers every listed operation within a few days

- **GIVEN** the shadow-phase build completed a purchasing cycle with every listed operation in nine days
- **WHEN** the comparison after the last operation reports that both databases are equal and no earlier run reported a mismatch
- **THEN** the gate of Phase 3 is recorded as met with the reported statistics, without waiting for more days

#### Scenario: The primary-store build covers every listed operation within a few days

- **GIVEN** the Phase 3 build completed a purchasing cycle with every listed operation in four days without a rollback, and the other conditions of the Phase 4 gate hold
- **WHEN** the comparison after the last operation reports that both databases are equal and no run on that build reported a mismatch
- **THEN** the gate of Phase 4 is recorded as met with the reported statistics, without waiting for more days

#### Scenario: The shadow phase finds a problem while a later change is in development

- **GIVEN** `08-primary-store-switch` is being developed on a branch created from the branch of `07-shadow-dual-write`
- **WHEN** the shadow-phase build records a mismatch whose cause is a defect in `07-shadow-dual-write`
- **THEN** the fix ships in a new shadow-phase build, it is merged into the branch of `08-primary-store-switch`, and the tests it affects pass on that branch before its pull request merges

#### Scenario: Starting Android before the iOS release change

- **GIVEN** `13-finalize-ios-3-0-0` is still open
- **WHEN** the Android foundation change is implemented on its own branch
- **THEN** the Phase 5 gate is recorded as unmet, no pull request of the change merges, and its branch adopts the shared interfaces of the finished `13-finalize-ios-3-0-0` before that pull request opens

#### Scenario: The shared changes of Android merge before the iOS submission

- **GIVEN** `13-finalize-ios-3-0-0` has merged into the feature branch, the user has confirmed build 429 that contains it, and no build has been submitted to the App Store
- **WHEN** the pull request with the changes that Phase 5 makes to the shared modules and to the iOS app meets every other merge condition and the user agrees to the merge
- **THEN** it merges into the feature branch, and build 430 is uploaded and tagged
- **AND** the user completes the full purchasing cycle on build 430 before it is submitted, without waiting for a build of the Android app

#### Scenario: A finding contradicts a later design

- **WHEN** the Swift Export spike recorded that Swift cannot implement a Kotlin `suspend` member, and a later change's design assumes it can
- **THEN** that change's first task records the disagreement and the change is updated through an ingest before any implementation task starts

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

The change that closes a phase with a build SHALL proceed in this order: its pull request carries the implementation together with the version and build number change; the pull request merges into the base branch of the phase; the build is made from the branch that this specification allows for it and tagged; the user confirms the build on a device; only then is the change archived, on a short-lived branch from the base branch merged through its own pull request. An Android build SHALL be confirmed on an emulator instead while the user has no Android phone: the change is archived after that check, and what only a phone can confirm is recorded as not verified in `decisions.md` of the change. An Android build that is checked on an emulator and is not uploaded SHALL be a release build of a reviewed commit, needs no tag, and MAY be made before the feature branch merges into `main`; the change SHALL be archived only after the commit that the checked build was made from is part of the base branch of the phase. The base branch of a phase SHALL be the feature branch until it merges into `main` and `main` afterwards. The Phase 6 change SHALL, after the device confirmation, complete the release checks and open the pull request that merges the feature branch into `main`, and SHALL then be archived on a short-lived branch from the base branch. Merging the feature branch into `main` and the work that follows that merge, which is creating the iOS release branch from the build tag, deleting the feature branch and removing the rules and workflow settings that name it, SHALL NOT be tasks of a change, and no change SHALL wait for them before it is archived; the work SHALL follow directly after the merge. An adjustment that is decided after the work of a change is complete SHALL be made in a new change or a pull request of its own and SHALL NOT keep the finished change open. Uploading an Android build to a Google Play track, submitting a build for review in a public store, the result of that review and the release to the public SHALL NOT be a task of a change, and no change SHALL wait for them before it is archived; the rules for a submission and for a fix after a rejection apply whether or not the change is archived. A build SHALL be submitted for review in a public store or released to the public only after the user has confirmed that same build on a device, including a build that fixes a rejection, and an emulator check does not replace this confirmation for an Android build; the first public release of the Android app SHALL follow the public release of iOS 3.0.0. A fix to a phase build that has already shipped SHALL be made on a branch named `kmp/phase-<n>-fix-<m>` created from the base branch of the phase, and SHALL increment only the build number; a fix to an iOS build after the feature branch merged SHALL follow "Distributed builds come only from the feature branch".

Consecutive changes of one phase MAY share one build and be confirmed on the device together. The design of each of these changes SHALL name the change whose build they share, which is the last of them, and the shared build SHALL follow these rules:

- The first of their pull requests SHALL merge only when every one of them has met all its merge conditions except the merge of the previous one, so that they merge one after another and the base branch of the phase can produce a fix of the build in use until then. Only the pull request of the last change carries the version and build number change.
- From the first of these merges until the last one, no build SHALL be made from the base branch and no other pull request SHALL merge into it. After the first merge, a problem of the build in use is fixed in the shared build, or the device returns to the rollback target.
- The confirmation of the shared build SHALL cover what each of these changes asks to be confirmed on the device, and the result SHALL be recorded for each of them.
- After the confirmation, the changes SHALL be archived in the order in which they merged. One pull request MAY carry these archives.

#### Scenario: The device check of a phase build fails

- **GIVEN** the Phase 2 build has been uploaded and tagged, and the change that closes Phase 2 is not yet archived
- **WHEN** the user reports a problem on the device
- **THEN** the fix is made on `kmp/phase-2-fix-1`, the next build keeps version 2.7.0 with a higher build number, and the change is archived only after the fixed build is confirmed

#### Scenario: Several changes of a phase share one build

- **GIVEN** `09-shared-store-core-and-pilot` to `12-migrate-orders-and-app-coordinator` share the build of the last one, and the pull request of `12-migrate-orders-and-app-coordinator` still waits for a check
- **WHEN** the pull request of `09-shared-store-core-and-pilot` meets every merge condition of its own
- **THEN** it does not merge yet; once the pull requests of all four changes only wait for the previous one, they merge in order, one build is uploaded from the feature branch, and the four changes are archived in order after the user has confirmed that build for each of them

#### Scenario: Archiving the change that ends the feature branch

- **GIVEN** the user has confirmed the last build of the frozen feature branch on the device, the release checks are complete, and the pull request that merges the feature branch into `main` is open
- **WHEN** the Phase 6 change is ready to be archived
- **THEN** it is archived through a pull request of its own into the feature branch without waiting for that merge, no new iOS build is made, and the archive reaches `main` together with the feature branch

#### Scenario: Archiving while the store review is still open

- **GIVEN** the user has confirmed the last build on the device, the release checks are complete, and the first store build has not been submitted or has no review result yet
- **WHEN** the Phase 6 change is ready to be archived
- **THEN** it is archived without waiting for the result, and a later rejection that needs a code change is fixed on the branch that "Distributed builds come only from the feature branch" allows at that time, without reopening the change

#### Scenario: The check of an Android build fails

- **GIVEN** the feature branch has merged into `main` and an Android build made from `main` fails its check, on a phone or on an emulator
- **WHEN** the fix is made
- **THEN** it is made on `kmp/phase-5-fix-1` created from `main`, and the Android change is archived only after the fixed build is confirmed

#### Scenario: No Android phone is available

- **GIVEN** a release build of the Android app has passed its check on an emulator, the commit that it was made from is part of the base branch of the phase, nothing has been uploaded to Google Play, and the user has no Android phone
- **WHEN** the Android change is ready to be archived
- **THEN** it is archived with the items that only a phone can confirm recorded as not verified, and the build is not released to the public until the user has confirmed it on a phone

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
- The entry gate of the phase to which the change belongs holds, and so does every installation, observation period and user confirmation that "Migration work flows through one feature branch and per-phase branches" requires before the merge; the evidence is recorded.
- The feature branch accepts merges. It does not while the release steps of a change have frozen it.

It SHALL be merged with a merge commit and only at the commit for which these conditions were checked. The pull request of a change whose behavior a later change of the same phase completes SHALL stay open until the pull request of that later change meets every condition except that the earlier one has merged. The pull requests of consecutive changes that share one build, as "Each phase closes in a fixed order" allows, SHALL likewise stay open until every one of them meets every condition except that the previous one has merged. In both cases they SHALL then merge in order, so that a fix can still ship from the feature branch in the meantime. Any other pull request SHALL NOT be merged without the user.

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
