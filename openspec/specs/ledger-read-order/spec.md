# ledger-read-order Specification

## Purpose

規定訂單與開團從資料庫讀出的順序，以及 App 內把同一份資料重新依日期排序時使用的同一條規則，讓日期相同的項目在每次載入、每個資料庫與每個平台都有固定順序。不涵蓋開團清單畫面依名稱排列同日期開團的規則 (見 `campaign-management`)，也不涵蓋客戶列與分析類別依金額的排序 (見 `customer-summary`、`order-category-assignment`)。

## Requirements

### Requirement: Orders and campaigns with equal dates are read in identifier order

Every read that returns the orders of the ledger SHALL order them by date from newest to oldest, and every read that returns the campaigns SHALL order them by open date from newest to oldest. Items whose dates are equal SHALL be ordered by identifier in ascending order, comparing the UTF-8 bytes of the identifiers; the comparison SHALL NOT depend on the language or region of the device and SHALL NOT compare digits by numeric value. Code that sorts already loaded orders or campaigns by date again, such as the orders within one day of the order list, the recent orders of the overview and the campaigns after one of them is saved, SHALL apply the same rule. A screen MAY apply a further order that its own specification defines, such as the campaign list, which orders campaigns with the same open date by name.

#### Scenario: Orders with the same date

- **GIVEN** four stored orders with the same date and the identifiers `b`, `A`, `a10` and `a2`, and one order with a later date
- **WHEN** the orders are read
- **THEN** the later order comes first, followed by `A`, `a10`, `a2` and `b`

#### Scenario: Campaigns opened on the same date

- **GIVEN** two stored campaigns with the same open date and the identifiers `campaign-2` and `campaign-10`
- **WHEN** the campaigns are read
- **THEN** `campaign-10` comes before `campaign-2`, because the digits are not compared by numeric value as a language-dependent ordering would do

#### Scenario: Saving an order does not leave it in a temporary position

- **GIVEN** a loaded order with the identifier `A` and a new order with the identifier `B` and the same date
- **WHEN** the new order is saved and the order list shows that day
- **THEN** `A` comes before `B`, the same as after the orders are loaded again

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