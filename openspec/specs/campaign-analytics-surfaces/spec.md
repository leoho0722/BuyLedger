# campaign-analytics-surfaces Specification

## Purpose

TBD - created by archiving change 'add-campaign-management'. Update Purpose after archive.

## Requirements

### Requirement: Dashboard shows an ongoing campaigns card

The dashboard SHALL show a card listing the ongoing campaigns, each with its derived progress and total amount. When there are no ongoing campaigns, the dashboard SHALL hide the card entirely rather than show an empty card.

#### Scenario: Card lists ongoing campaigns

- **WHEN** there is at least one ongoing campaign
- **THEN** the dashboard shows the ongoing campaigns card with each ongoing campaign's progress and amount

#### Scenario: Card hidden when none ongoing

- **WHEN** there are no ongoing campaigns
- **THEN** the dashboard does not render the ongoing campaigns card


<!-- @trace
source: add-campaign-management
updated: 2026-05-30
code:
  - apps/apple/BuyLedgerTests/OrdersFeatureTests.swift
  - apps/apple/BuyLedger/Features/Campaigns/CampaignEditView.swift
  - apps/apple/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewBaseline.1.png
  - apps/apple/BuyLedgerTests/__Snapshots__/SnapshotTests/blBarChartThirtyDaysBaseline.2.png
  - apps/apple/BuyLedger/Features/Insights/InsightsView.swift
  - apps/apple/BuyLedgerTests/SnapshotTests.swift
  - apps/apple/BuyLedger/Features/App/RootFeature.swift
  - apps/apple/BuyLedger/Core/Persistence/CampaignPersistence.swift
  - apps/apple/BuyLedger/Features/Campaigns/CampaignListView.swift
  - apps/apple/BuyLedger/Features/Campaigns/CampaignFormatters.swift
  - apps/apple/BuyLedger/Features/Dashboard/DashboardView.swift
  - apps/apple/BuyLedger/Core/Domain/LedgerOrder+Samples.swift
  - apps/apple/BuyLedger/Features/Campaigns/CampaignEditFeature.swift
  - apps/apple/BuyLedgerTests/CampaignFeatureTests.swift
  - apps/apple/BuyLedgerTests/__Snapshots__/SnapshotTests/insightsViewBaseline.2.png
  - apps/apple/BuyLedgerTests/OrdersFeaturePerformanceTests.swift
  - apps/apple/BuyLedger/Core/Dependencies/CampaignRepository.swift
  - apps/apple/BuyLedgerTests/__Snapshots__/SnapshotTests/dashboardViewBaseline.2.png
  - apps/apple/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewBaseline.2.png
  - apps/apple/BuyLedgerTests/OrderCalculationTests.swift
  - apps/apple/BuyLedgerTests/OrderPersistenceTests.swift
  - apps/apple/BuyLedger/Features/Orders/OrderEditFeature.swift
  - apps/apple/BuyLedger/Features/Orders/OrderEditView.swift
  - apps/apple/BuyLedger/Features/Orders/OrdersFeature.swift
  - apps/apple/BuyLedger/Features/Campaigns/CampaignDetailView.swift
  - apps/apple/BuyLedger/Features/Campaigns/CampaignSummary.swift
  - apps/apple/BuyLedger/Features/App/RootTab.swift
  - apps/apple/BuyLedger/Core/Domain/LedgerOrder.swift
  - apps/apple/BuyLedgerTests/CampaignIntegrationTests.swift
  - apps/apple/BuyLedger/Core/Persistence/OrderRecord.swift
  - apps/apple/BuyLedger/Core/Domain/Campaign+Samples.swift
  - apps/apple/BuyLedgerTests/CampaignSummaryTests.swift
  - apps/apple/BuyLedgerTests/OrderEditFeatureTests.swift
  - apps/apple/BuyLedgerTests/__Snapshots__/SnapshotTests/orderDetailCostBreakdownBaseline.2.png
  - apps/apple/BuyLedger/Core/Domain/PaymentReceiptStatus.swift
  - apps/apple/BuyLedger/Core/Persistence/OrderPersistence.swift
  - apps/apple/BuyLedgerTests/__Snapshots__/SnapshotTests/orderEditViewBaseline.2.png
  - apps/apple/BuyLedgerTests/__Snapshots__/SnapshotTests/ordersCompactViewLongContentBaseline.2.png
  - apps/apple/BuyLedger/Core/Persistence/PersistenceContainer.swift
  - apps/apple/BuyLedger/Core/Domain/CampaignStatus.swift
  - apps/apple/BuyLedgerTests/CampaignPersistenceTests.swift
  - apps/apple/BuyLedger/Core/Persistence/BuyLedgerSchema.swift
  - apps/apple/BuyLedgerTests/RootFeatureTests.swift
  - apps/apple/BuyLedger/Core/Dependencies/OrderRepository.swift
  - apps/apple/BuyLedger/Features/App/RootSidebarLayout.swift
  - apps/apple/BuyLedger/Core/Persistence/CampaignRecord.swift
  - apps/apple/BuyLedger/Features/App/RootTabLayout.swift
  - apps/apple/BuyLedger/Core/Domain/Campaign.swift
  - apps/apple/BuyLedger/Features/Campaigns/CampaignFeature.swift
-->

---
### Requirement: Insights shows a per-campaign profit ranking

The insights view SHALL show a bar chart that ranks campaigns by profit, where each campaign's profit is computed by aggregating its member orders. Campaigns without member orders SHALL be excluded from the ranking. Campaigns with equal profit SHALL be ordered by name with the lookup name ordering, and by the Unicode scalar values of the names when that ordering finds them equal; campaigns with equal profit and the same name SHALL be ordered by the UTF-8 bytes of their identifiers, so that the order is the same on every load and on every platform.

#### Scenario: Profit ranking is shown

- **WHEN** at least one campaign has member orders
- **THEN** insights shows a bar chart of campaigns ranked by profit

##### Example: profit ranking order

- **GIVEN** campaigns with profits Camp-A=3000, Camp-B=1200, Camp-C=4500
- **WHEN** the ranking is computed
- **THEN** the bars appear in order Camp-C, Camp-A, Camp-B

#### Scenario: Campaigns with equal profit

- **GIVEN** campaigns with profits `Item 10` = 500, `Item 2` = 500 and `Tea` = 800
- **WHEN** the ranking is computed
- **THEN** the campaigns are listed as `Tea`, `Item 2`, `Item 10` with the ranks 1, 2 and 3

#### Scenario: Campaigns with equal profit and the same name

- **GIVEN** four stored campaigns named `Tea` with the identifiers `b`, `a2`, `A` and `a10`
- **WHEN** the ranking is computed
- **THEN** they are listed in the identifier order `A`, `a10`, `a2`, `b`

#### Scenario: Campaigns with equal profit whose names differ in Unicode form

- **GIVEN** two campaigns with equal profit, one named U+304C with the identifier `1` and one named U+304B U+3099 with the identifier `2`
- **WHEN** the ranking is computed
- **THEN** the campaign with the identifier `2` comes first, because U+304B is smaller than U+304C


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
### Requirement: Selecting a campaign navigates to its detail

The system SHALL provide a navigation action that switches to the campaign tab and opens the selected campaign's detail. Tapping a campaign in the dashboard ongoing campaigns card or in the insights profit ranking SHALL trigger this navigation. The surface that shows the campaign SHALL resolve it from the ledger content it displays. When the ledger no longer contains the campaign, the app SHALL switch to the campaign tab without opening a detail.

#### Scenario: Navigate from the dashboard card

- **WHEN** the user taps a campaign in the dashboard ongoing campaigns card
- **THEN** the app switches to the campaign tab and opens that campaign's detail

#### Scenario: Navigate from the insights ranking

- **WHEN** the user taps a campaign bar in the insights profit ranking
- **THEN** the app switches to the campaign tab and opens that campaign's detail

#### Scenario: The selected campaign no longer exists

- **GIVEN** the ledger content of the surface no longer contains the campaign the user taps
- **WHEN** the user taps it
- **THEN** the app switches to the campaign tab and does not open a detail

---
### Requirement: Campaign analytics attribute pre-merge amounts from leaf orders

Every campaign analytics surface — the dashboard ongoing campaigns card, the insights per-campaign profit ranking, and the campaign detail summary (including the distribution list) — SHALL compute a campaign's member set from "leaf" orders: orders whose merged-source list is empty and whose campaign list contains the campaign name. Orders produced by a merge SHALL NOT be campaign members; their revenue enters through their pre-merge source orders, each with its own original campaigns, amounts, receipt status, and order date. Membership SHALL impose no additional status restriction beyond the pre-existing aggregation rules, so merged-away source orders keep contributing exactly as they did before the merge. The delivery-progress denominator SHALL exclude merged orders in the same way it already excludes cancelled orders, because a merged-away order no longer awaits delivery on its own. Because multi-selection is offered only in merge contexts, leaf orders carry at most one campaign and the attribution is exact; as a defensive rule, a leaf order that nevertheless carries multiple campaigns SHALL contribute its full amounts to each of them.

#### Scenario: Merged order's revenue enters campaign aggregates through its sources

- **WHEN** leaf orders A (campaigns ["May-JP"], profit 1000) and B (campaigns ["June-KR"], profit 2000) have been merged into order M
- **THEN** the profit ranking and campaign summaries show May-JP +1000 and June-KR +2000, and M contributes to neither campaign

##### Example: campaign attribution matrix

| Order | Leaf | Status    | Campaigns               | Profit | May-JP | June-KR |
| ----- | ---- | --------- | ----------------------- | ------ | ------ | ------- |
| A     | yes  | merged    | ["May-JP"]              | 1000   | +1000  | —       |
| B     | yes  | merged    | ["June-KR"]             | 2000   | —      | +2000   |
| M     | no   | shipping  | ["May-JP", "June-KR"]   | 3000   | —      | —       |
| C     | yes  | delivered | ["May-JP"]              | 500    | +500   | —       |

#### Scenario: Campaign membership uses list containment

- **WHEN** a campaign summary is computed for "May-JP"
- **THEN** its member orders are exactly the leaf orders whose campaign list contains "May-JP"

#### Scenario: Delivery progress ignores merged-away members

- **WHEN** a campaign has members with statuses delivered, merged, and shipping
- **THEN** the delivery-progress denominator counts only the delivered and shipping members, and the merged member is excluded like a cancelled one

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
### Requirement: Insights analysis range is owned by feature state and persists

The insights view's selected analysis range (for example, the trailing-twelve-months selection) SHALL be owned by the insights screen's shared store, not by the app coordinator and not by transient view-local state. While the app is running, the selected range SHALL persist when the user leaves the insights surface and returns, including switching tabs on iPhone and switching the selected sidebar destination on iPad, and SHALL NOT reset to its default on return. Changing the range SHALL update the store through a dedicated intent.

#### Scenario: Range persists across navigating away and back

- **WHEN** the user selects a non-default analysis range on the insights view, leaves the insights surface, and returns to it
- **THEN** the insights view shows the previously selected range rather than the default

#### Scenario: Range persists across iPad sidebar switches

- **WHEN** on iPad the user selects a non-default analysis range, switches the sidebar to another destination, and switches back to insights
- **THEN** the insights view still shows the previously selected range

#### Scenario: The range lives with the surface that owns it

- **WHEN** the owner of the analysis range is inspected
- **THEN** it is held by the insights store rather than by the app coordinator

---
### Requirement: Order and campaign data are loaded when the app launches

The app SHALL request the orders and the campaigns as soon as the main interface appears after launch, without waiting for the user to visit the orders or campaigns tab, so that the overview's ongoing campaigns card and the insights per-campaign profit ranking show their content on a cold launch. A retry from the overview, the insights or the customers screen SHALL request the orders again. Automatic closing of campaigns past their closing date SHALL be evaluated and stored by the campaigns side only, at the moments defined by the campaign management requirement for the automatic transition.

#### Scenario: The overview shows ongoing campaigns on a cold launch

- **GIVEN** the stored data contains the ongoing campaign 四月韓國團 with orders
- **WHEN** the app is launched and the user stays on the overview without opening the campaigns tab
- **THEN** the overview shows the ongoing campaigns card listing 四月韓國團

#### Scenario: Insights shows the per-campaign ranking on a cold launch

- **GIVEN** the stored data contains campaigns with attributed orders
- **WHEN** the app is launched and the user opens the insights tab first
- **THEN** the per-campaign profit ranking lists those campaigns without the user visiting the campaigns tab

#### Scenario: Retrying after a failed first load shows the data

- **GIVEN** the first read of the orders fails and the overview shows the load failure with a retry button
- **WHEN** the user taps retry and the second read succeeds
- **THEN** the overview shows the order data

#### Scenario: Opening the orders tab after a failed first load requests the orders again

- **GIVEN** the first read of the orders at launch fails
- **WHEN** the user opens the orders tab and the next read succeeds
- **THEN** the orders list shows the orders without any other screen having retried

#### Scenario: A campaign past its closing date is closed once

- **GIVEN** the ongoing campaign 三月日本團 has a closing date before the injected current time
- **WHEN** the campaigns are loaded at launch
- **THEN** 三月日本團 is stored as closed exactly once, and the orders side performs no campaign write
