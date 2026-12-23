# financial-formula-parity Specification

## Purpose

確保遷移期間同一個財務公式的 Swift 實作與 Kotlin 實作，對同一份輸入算出逐位相同的結果：以 Swift 現行實作錄製的 JSON fixture 為共同基準，兩端各自以它驗證。不涵蓋公式本身的業務定義 (見 `order-financial-formula`、`quote-pricing-formula`)，也不涵蓋資料庫內金額的存放 (見 `shared-ledger-database`)。

## Requirements

### Requirement: Parity fixtures are recorded from the current Swift implementation

The repository SHALL keep one JSON fixture file per formula subject under `shared/fixtures/parity/`: `order-summary`, `fee-entry-resolution`, `quote-pricing`, `dashboard-stats`, `insights-stats`, `campaign-summary`, `customer-rows`, `revenue-attribution`, `campaign-auto-close` and `decimal-arithmetic`. Each file SHALL contain `formatVersion`, `subject` and a list of cases, each with a `name`, an `input` and an `expected` object. The `expected` objects SHALL be produced by running the current Swift implementation in an explicitly enabled recording mode; the inputs SHALL be built by literal constructors in the test code. Names in fixture cases SHALL use ASCII letters, digits and spaces only, and no two names in a case SHALL differ only in letter case, so that the expected name order is the same under every locale. In `customer-rows` and in the category breakdown and the campaign profit ranking of `insights-stats`, items with equal amounts SHALL be ordered by name with the lookup name ordering, and by the Unicode scalar values of the names when that ordering finds them equal; each of these three results SHALL be covered by at least one case with equal amounts. Every amount, fee rate and exchange rate in the input of a case SHALL have at most five decimal places and at most twelve integer digits, so that the sums and products of such values stay far below 38 significant digits and exact arithmetic gives the same digits as Swift `Decimal`. Continuous integration SHALL never run in recording mode.

#### Scenario: Recording the fixtures

- **WHEN** the parity tests run with recording mode explicitly enabled
- **THEN** each fixture file is rewritten with the inputs from the test constructors and the outputs of the current Swift implementation

#### Scenario: Continuous integration runs the parity tests

- **WHEN** the parity tests run without recording mode enabled
- **THEN** no fixture file is written

#### Scenario: Name order in a fixture

- **WHEN** a `campaign-summary` case contains orders from the customers named `Item 10` and `Item 2`
- **THEN** its expected customer distribution places `Item 2` before `Item 10`, and the case contains no name outside ASCII letters, digits and spaces

#### Scenario: Two customers with the same total

- **GIVEN** a `customer-rows` case in which the customers `Bob` and `Amy` have the same total spent
- **WHEN** the case is recorded
- **THEN** its expected rows place `Amy` before `Bob`, and recording the case again produces the same order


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
### Requirement: The Swift implementation is verified against the committed fixtures

While a Swift implementation of a fixture subject exists, a Swift test SHALL recompute every case of that subject from the committed `input` and SHALL fail when any field differs from the committed `expected`. The test SHALL also fail when the committed `input` differs from the input produced by the test constructor. A change that alters a Swift formula SHALL re-record the affected fixtures in the same pull request.

#### Scenario: A formula changes without re-recording

- **WHEN** the order cost summation is altered and the parity tests run in comparison mode
- **THEN** the `order-summary` parity test fails and names the first differing case and field

#### Scenario: Only the JSON input is edited

- **WHEN** a fixture's `input` is edited by hand without changing the test constructor
- **THEN** the parity test for that subject fails before comparing outputs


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
### Requirement: Fixtures express decimal values as canonical decimal strings

Every amount, rate and `Decimal` ratio in a fixture SHALL be a canonical decimal string, and every `Decimal` ratio SHALL be the value that the Swift formula returns after its rounding to ten decimal places: plain notation with `.` as the decimal separator, a leading `-` for negative values, no exponent, no grouping separators, no trailing fractional zeros and no trailing decimal point, with zero and negative zero both written as `0`. Amounts that a quote derives from a foreign amount divided by an exchange rate, whose quotient may not terminate, SHALL be recorded rounded to four decimal places with halves rounded away from zero, and both implementations SHALL apply the same rounding before comparing them; the quoted price and the ratios SHALL be recorded as the formulas return them. A value that does not exist SHALL be JSON `null`. Display ratios that the Swift implementation computes as `Double`, including the length of the monthly goal bar, SHALL be recorded as JSON numbers and compared with a relative tolerance of `1e-12`; the monthly goal percentage that the overview shows SHALL be recorded as an integer. A canonical decimal string SHALL be read only by a parser that accepts an optional leading `-`, digits, and an optional `.` followed by digits over the whole string with at most 38 significant digits, and that reports a failure for any other input instead of returning the value of a leading part or a shortened value. Instants SHALL be integer milliseconds since the Unix epoch, converted from a `Date` by multiplying its seconds since the Unix epoch by 1000 and rounding down to the whole millisecond, so that converting a millisecond value to a `Date` and back returns the same value, and subjects that depend on the current time or a calendar SHALL carry `nowEpochMillis`, an IANA `timeZone` and the calendar `firstWeekday` in their input. The conversion SHALL produce identical output regardless of the process locale.

#### Scenario: Converting decimal values

- **WHEN** decimal values are converted to canonical strings
- **THEN** the output follows the canonical form

##### Example: canonical decimal strings

| Decimal value | Canonical string |
| ------------- | ---------------- |
| 100.00 | 100 |
| -0.50 | -0.5 |
| 0.000 | 0 |
| -0 | 0 |
| 1234567.891 | 1234567.891 |
| 0.0001 | 0.0001 |

#### Scenario: Locale does not affect the conversion

- **WHEN** the same decimal values are converted under the `en_US_POSIX`, `zh_Hant_TW` and `de_DE` locales
- **THEN** all three conversions produce byte-identical strings

#### Scenario: Reading a string that is not a canonical decimal

- **WHEN** the fixture reader parses `1,5`, `12abc`, `-`, `1e3`, ` 1`, an empty string or `123456789012345678901234567890.123456789`
- **THEN** each parse fails, and none of them returns a decimal value

#### Scenario: A millisecond value survives a round trip

- **GIVEN** 10,000 consecutive millisecond values starting at `1700000000000`
- **WHEN** each value is converted to a `Date` and back
- **THEN** every result equals the original value

#### Scenario: An amount converted with an exchange rate

- **GIVEN** a `quote-pricing` case whose exchange rate snapshot has the base `TWD` and a `JPY` rate of `4.75`
- **WHEN** the item price `1200` in `JPY` is converted to `TWD` and recorded
- **THEN** the expected item amount in `TWD` is `252.6316`

#### Scenario: A growth rate without a previous value

- **WHEN** a dashboard stats case has zero revenue in the previous month
- **THEN** its expected revenue delta is JSON `null`, while an order summary case with zero revenue keeps the margin `0` that the Swift implementation returns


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
### Requirement: Fixture cases cover the boundaries of every subject

The committed fixtures SHALL include cases for: orders in more than one currency; an order with zero revenue; a margin and a growth ratio whose quotients do not terminate; a cardless deduction that would exceed the charged amount; every combination of fee calculation, rate base and rounding that the fee entry model allows; a merged proportional fee entry whose order summary is then computed under each rounding mode; two orders merged with the same fee rate of three percentage decimals; a quote whose converted amount is a whole number and one whose item price and shipping add up to a whole number only together, each with a fee that rounds down; the sum and the product of an amount with four decimal places and an amount with twelve integer digits, which verify that no digit is dropped; a merged result together with its source orders; a cancelled merged result; month boundaries evaluated in two different time zones; stepping back whole months from the last day of a month; a thirty-day window that crosses a daylight saving change in `America/Los_Angeles`; a previous month with zero revenue; a monthly goal percentage that a floating-point calculation would report one lower, a percentage just below 100 and a loss against a goal; two orders with the same date among the recent orders; heatmap inputs that differ only in `firstWeekday`, which the Swift heatmap ignores because it always starts weeks on Monday; customer and category names with leading or trailing spaces and names made only of spaces; a campaign that is ongoing on its close date and closed the day after, in the `campaign-auto-close` subject; a customer whose orders are all cancelled; and two customers and two categories with equal amounts whose names sort differently under natural number ordering and plain character ordering. The `decimal-arithmetic` subject SHALL record the Swift results of the decimal operations that the formulas use: a division followed by rounding to ten decimal places for quotients such as `2 / 3`, `1 / 6` and `137 / 1290` and their negatives, for a quotient greater than one, a quotient below one tenth and quotients that lie exactly halfway between two values of ten decimal places, so that rounding to ten significant digits or rounding halves to even fails at least one case; the rounding of a percentage to two decimal places, and the rounding of positive and negative amounts to whole numbers with each rounding mode.

#### Scenario: Reviewing fixture coverage

- **WHEN** the fixture files are reviewed against the coverage list
- **THEN** each listed boundary is represented by at least one named case

#### Scenario: A quotient that distinguishes truncation from rounding

- **GIVEN** the `decimal-arithmetic` case that divides `2` by `3`
- **WHEN** the case is recorded from the Swift implementation
- **THEN** its expected value is `0.6666666667`, the quotient rounded to ten decimal places with halves rounded away from zero

#### Scenario: Quotients that distinguish the scale and the tie rule

- **WHEN** the `decimal-arithmetic` divisions are recorded from the Swift implementation
- **THEN** the expected values are those of the example

##### Example: quotients rounded to ten decimal places

| Dividend | Divisor | Expected | A wrong rule that this case catches |
| -------- | ------- | -------- | ----------------------------------- |
| 7 | 3 | 2.3333333333 | ten significant digits |
| 1 | 30 | 0.0333333333 | ten significant digits |
| 1 | 20000000000 | 0.0000000001 | halves to even |
| -1 | 20000000000 | -0.0000000001 | halves rounded up |
| 12345678905 | 100000000000 | 0.1234567891 | halves to even |

#### Scenario: Adding a small fraction to a large amount

- **GIVEN** the `decimal-arithmetic` case that adds `0.0001` to `999999999999`
- **WHEN** the case is recorded from the Swift implementation
- **THEN** its expected value is `999999999999.0001`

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
### Requirement: The Kotlin implementation is verified against the committed fixtures on every target

For every fixture subject, a Kotlin test in the module that implements the subject SHALL recompute every case from the committed `input` and SHALL compare every field with the committed `expected`, on both the Android host target and the `iosSimulatorArm64` target. `Decimal` fields, including the ratios that the formulas round to ten decimal places, SHALL be compared by exact equality of their canonical decimal strings, and the monthly goal percentage SHALL be compared as an exact integer. Display ratios recorded as JSON numbers SHALL be compared with a relative tolerance of at most `1e-12`. A failure SHALL name the subject, the case and the path of the first differing field. A formula that throws SHALL be reported with the subject, the case and the exception, and SHALL NOT stop the remaining cases of the subject. A subject whose fixture file contains no case SHALL fail. A fixture value that the Kotlin model cannot parse, such as an unknown enumeration value, SHALL fail the test instead of skipping the case.

#### Scenario: Every case is executed on both targets

- **GIVEN** the committed fixtures of the subjects assigned to a module contain a known total number of cases
- **WHEN** that module's Kotlin parity tests run on the Android host target and on the `iosSimulatorArm64` target
- **THEN** each target reports that same number of executed cases with zero failures

#### Scenario: A Kotlin formula diverges

- **GIVEN** the Kotlin order summary omits one cost component
- **WHEN** the Kotlin parity tests run
- **THEN** the `order-summary` test fails and names the first differing case and the `totalCost` field

#### Scenario: A display ratio differs in the last binary digit

- **GIVEN** a campaign summary case whose expected `receivedRatio` is `0.3333333333333333`
- **WHEN** the Kotlin implementation computes `0.33333333333333337`
- **THEN** the case passes because the relative difference is below `1e-12`

#### Scenario: An unknown enumeration value

- **GIVEN** a fixture case whose order status is a value that the Kotlin `OrderStatus` does not define
- **WHEN** the Kotlin parity tests run
- **THEN** the test for that subject fails and reports the subject, the case and the value

#### Scenario: A Kotlin formula throws

- **GIVEN** a Kotlin formula throws an exception for the first of two fixture cases, and its result for the second case differs from the fixture
- **WHEN** the Kotlin parity tests run
- **THEN** the test for that subject fails, names the first case with the exception, and also names the second case with its first differing field

#### Scenario: A fixture file without cases

- **WHEN** the Kotlin parity tests run against a fixture file whose list of cases is empty
- **THEN** the test for that subject fails and names the subject


<!-- @trace
source: 04-kmp-domain-parity
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/CustomerRowsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/FeeEntryEditingParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/InsightsStatsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/OrderMutationParity.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/IosPlatformModule.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/androidMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.android.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/Campaign.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCode.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CustomerTier.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeCalculation.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeEntryOrigin.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemValue.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRateBase.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRounding.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FxRateSnapshot.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendar.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCustomer.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrder.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrderItem.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrdering.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameCollator.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderFeeEntry.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderSourceInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentMethodInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentReceiptStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PhotoRef.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnum.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespace.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DecimalArithmeticParity.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollator.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.ios.kt
  - shared/domain/build.gradle.kts
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/Amounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoClose.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignProfitRank.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CustomerRows.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/DashboardStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversion.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeBaseAmounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsDateRange.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsHeatmap.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LedgerReadOrder.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulas.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryResolver.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderMerging.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/QuotePricing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/RevenueAttribution.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignAutoCloseParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CustomerRowsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DashboardStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryEditingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryResolutionParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/InsightsStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderMutationParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCalendar.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/QuotePricingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RevenueAttributionParity.kt
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/customer-rows.json
  - shared/fixtures/parity/fee-entry-editing.json
  - shared/fixtures/parity/insights-stats.json
  - shared/fixtures/parity/order-mutation.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/androidHostTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.android.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifference.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCampaign.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityFixture.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityOrder.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityPaymentMethodFlags.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySerializers.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/parity-support/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.ios.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/androidHostTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalOracleTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCodeTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendarTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrderingTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/NameKeyTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnumTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifferenceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubjectTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/AppleWhitespaceTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollatorTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoCloseTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignSummaryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CustomerRowsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/DashboardStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversionTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/InsightsStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulasTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderMergingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/QuotePricingTest.kt
  - shared/domain/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorFixtureTest.kt
-->

---
### Requirement: Fixtures are embedded into the Kotlin test sources at build time

The shared Gradle build SHALL generate the Kotlin parity test data of each module from the fixture files in `shared/fixtures/parity/` that are assigned to that module, during the build, so that tests on every target read the same content without accessing repository paths at run time. The assignment of subjects to modules SHALL be declared in one place, every fixture file in that directory SHALL be assigned for verification to exactly one module, and a check in the shared build SHALL fail on a file that is assigned to no module or to more than one. The generation task SHALL declare the assigned fixture files as its input and SHALL run again whenever one of them changes. A generated source SHALL split the content of a fixture file into string constants that each stay below the limit of the JVM class file format, 65,535 bytes, and the text that the tests read SHALL equal the committed file.

#### Scenario: A fixture file changes

- **GIVEN** the parity tests have run once
- **WHEN** one fixture file is edited and the tests run again
- **THEN** the generation task of the module that owns the file runs again instead of being reported as up to date

#### Scenario: A fixture file larger than one string constant

- **GIVEN** `insights-stats.json` is larger than 65,535 bytes
- **WHEN** the module that owns it is compiled and its tests run on the Android host target
- **THEN** the compilation succeeds and the text that the tests read equals the committed file

#### Scenario: Nothing changed

- **WHEN** the parity tests run twice without any change under `shared/`
- **THEN** the generation task is reported as up to date on the second run

#### Scenario: A fixture file without a module

- **WHEN** a JSON file is added to `shared/fixtures/parity/` without an entry in the assignment
- **THEN** the shared build check fails and names the file


<!-- @trace
source: 04-kmp-domain-parity
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/CustomerRowsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/FeeEntryEditingParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/InsightsStatsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/OrderMutationParity.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/IosPlatformModule.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/androidMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.android.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/Campaign.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCode.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CustomerTier.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeCalculation.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeEntryOrigin.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemValue.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRateBase.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRounding.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FxRateSnapshot.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendar.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCustomer.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrder.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrderItem.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrdering.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameCollator.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderFeeEntry.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderSourceInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentMethodInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentReceiptStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PhotoRef.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnum.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespace.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DecimalArithmeticParity.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollator.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.ios.kt
  - shared/domain/build.gradle.kts
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/Amounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoClose.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignProfitRank.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CustomerRows.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/DashboardStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversion.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeBaseAmounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsDateRange.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsHeatmap.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LedgerReadOrder.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulas.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryResolver.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderMerging.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/QuotePricing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/RevenueAttribution.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignAutoCloseParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CustomerRowsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DashboardStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryEditingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryResolutionParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/InsightsStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderMutationParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCalendar.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/QuotePricingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RevenueAttributionParity.kt
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/customer-rows.json
  - shared/fixtures/parity/fee-entry-editing.json
  - shared/fixtures/parity/insights-stats.json
  - shared/fixtures/parity/order-mutation.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/androidHostTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.android.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifference.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCampaign.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityFixture.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityOrder.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityPaymentMethodFlags.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySerializers.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/parity-support/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.ios.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/androidHostTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalOracleTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCodeTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendarTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrderingTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/NameKeyTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnumTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifferenceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubjectTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/AppleWhitespaceTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollatorTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoCloseTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignSummaryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CustomerRowsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/DashboardStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversionTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/InsightsStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulasTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderMergingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/QuotePricingTest.kt
  - shared/domain/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorFixtureTest.kt
-->

---
### Requirement: Kotlin decimal arithmetic follows one mode aligned with Swift Decimal

Shared Kotlin formulas SHALL add, subtract and multiply decimal values exactly, and SHALL divide only through the shared decimal arithmetic object in `:core-model`, whose functions state the scale and rounding that the formula layer defines: a margin or growth ratio SHALL be rounded to ten decimal places with halves rounded away from zero; a percentage SHALL be rounded to two decimal places with halves rounded away from zero before it becomes a rate; the monthly goal percentage SHALL be the profit multiplied by 100 and divided by the goal, truncated to a whole number; and a quotient that a formula rounds afterwards, such as the quoted price or an amount converted with an exchange rate, SHALL be computed to at least 50 significant digits truncated toward zero before that rounding. A quoted foreign amount SHALL be converted with one division by the exchange rate, or with one multiplication when the exchange rate snapshot is based on the source currency, SHALL NOT be multiplied by an inverse that was computed beforehand, and SHALL be the sum of the item price and the foreign domestic shipping where a fee uses that sum. A merged proportional fee whose two rates are equal, or of which only one side has a base amount other than zero, SHALL keep that rate unchanged. Every other weighted rate SHALL be such a truncated quotient, converted to a percentage and rounded once, and SHALL NOT pass through the ratio that is rounded to ten decimal places. Every value that the shared decimal arithmetic object returns SHALL carry no decimal mode, so that later additions and multiplications stay exact. A fee amount that is rounded to a whole number SHALL first be rounded to ten decimal places with halves rounded away from zero, as in the Swift implementation; an unrounded fee amount SHALL be kept as it is. Amounts SHALL be rounded to integers only through the shared rounding functions that correspond to the Swift `FeeRounding` cases and the quote price rounding, and the direction of each rounding for negative amounts SHALL be taken from the recorded `decimal-arithmetic` and `fee-entry-editing` cases. Formula code SHALL NOT construct its own decimal mode. Amounts, ratios and every value that is stored SHALL equal the recorded Swift results digit for digit.

#### Scenario: Searching for ad hoc decimal modes

- **WHEN** the `commonMain` sources of the `:domain` module are searched for `DecimalMode(`
- **THEN** no match is found outside the shared decimal arithmetic object in `:core-model`

#### Scenario: Rounding a negative amount

- **GIVEN** the `fee-entry-editing` fixture records the Swift result of rounding `-12.5` with each of the round up, round half up and round down options
- **WHEN** the Kotlin rounding functions round `-12.5` with the same options
- **THEN** each result equals the recorded Swift result

#### Scenario: A quotient that distinguishes truncation from rounding

- **GIVEN** the `decimal-arithmetic` case that divides `2` by `3` records `0.6666666667`
- **WHEN** the Kotlin ratio function divides `2` by `3`
- **THEN** the result is `0.6666666667`

#### Scenario: Merging two proportional fee entries

- **GIVEN** order A has a proportional fee of 5% on a base of 1000 and order B has the same fee at 3% on a base of 2000
- **WHEN** the Kotlin merge combines the two orders
- **THEN** the merged fee rate is `0.0367`, the value that the recorded Swift merge returns

#### Scenario: Merging two orders with the same rate

- **GIVEN** order A has a proportional fee of 3.666% on a base of 12,000 and order B has the same fee at 3.666% on a base of 8,000
- **WHEN** the Kotlin merge combines the two orders
- **THEN** the merged fee rate is `0.03666`, the value that the recorded Swift merge returns

#### Scenario: A quoted amount that is whole after the conversion

- **GIVEN** a quote of 475 JPY at a rate of 4.75 JPY per TWD, with a fee of 1% on the foreign card payment that is rounded down
- **WHEN** the Kotlin quote formula computes the fee
- **THEN** the fee is `1`, the value that the recorded Swift quote returns

#### Scenario: A quoted fee that is whole although the conversion does not terminate

- **GIVEN** a quote of 15708 JPY at a rate of 4.7124 JPY per TWD, with a fee of 1.5% on the foreign card payment that is rounded down
- **WHEN** the Kotlin quote formula computes the fee
- **THEN** the fee is `50`, the value that the recorded Swift quote returns

#### Scenario: A weighted rate that rounding twice would change

- **GIVEN** order A has a proportional fee of 3.66% on a base of 10,000,001 and order B has the same fee at 3.67% on a base of 9,999,999
- **WHEN** the Kotlin merge combines the two orders
- **THEN** the merged fee rate is `0.0366`, the value that the recorded Swift merge returns

#### Scenario: A quotient is used in a later multiplication

- **GIVEN** the Kotlin ratio function has divided `2` by `3`
- **WHEN** its result is multiplied by `123456789012.3456`
- **THEN** the product is `82304526012.34562630041152`

#### Scenario: Quotients that distinguish the scale and the tie rule

- **WHEN** the Kotlin ratio function computes the recorded `decimal-arithmetic` divisions `7 / 3`, `1 / 30`, `-1 / 20000000000` and `12345678905 / 100000000000`
- **THEN** the results are `2.3333333333`, `0.0333333333`, `-0.0000000001` and `0.1234567891`


<!-- @trace
source: 04-kmp-domain-parity
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/CustomerRowsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/FeeEntryEditingParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/InsightsStatsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/OrderMutationParity.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/IosPlatformModule.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/androidMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.android.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/Campaign.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCode.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CustomerTier.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeCalculation.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeEntryOrigin.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemValue.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRateBase.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRounding.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FxRateSnapshot.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendar.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCustomer.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrder.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrderItem.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrdering.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameCollator.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderFeeEntry.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderSourceInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentMethodInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentReceiptStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PhotoRef.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnum.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespace.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DecimalArithmeticParity.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollator.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.ios.kt
  - shared/domain/build.gradle.kts
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/Amounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoClose.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignProfitRank.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CustomerRows.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/DashboardStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversion.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeBaseAmounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsDateRange.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsHeatmap.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LedgerReadOrder.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulas.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryResolver.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderMerging.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/QuotePricing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/RevenueAttribution.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignAutoCloseParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CustomerRowsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DashboardStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryEditingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryResolutionParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/InsightsStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderMutationParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCalendar.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/QuotePricingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RevenueAttributionParity.kt
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/customer-rows.json
  - shared/fixtures/parity/fee-entry-editing.json
  - shared/fixtures/parity/insights-stats.json
  - shared/fixtures/parity/order-mutation.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/androidHostTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.android.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifference.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCampaign.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityFixture.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityOrder.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityPaymentMethodFlags.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySerializers.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/parity-support/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.ios.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/androidHostTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalOracleTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCodeTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendarTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrderingTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/NameKeyTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnumTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifferenceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubjectTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/AppleWhitespaceTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollatorTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoCloseTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignSummaryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CustomerRowsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/DashboardStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversionTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/InsightsStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulasTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderMergingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/QuotePricingTest.kt
  - shared/domain/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorFixtureTest.kt
-->

---
### Requirement: Name ordering in shared formulas is supplied by the platform

Shared formulas that order items by name SHALL receive the ordering as an injected `NameCollator` and SHALL NOT embed a fixed ordering rule. The Kotlin tests on the Android host SHALL use a natural ordering for ASCII names that reproduces the order recorded in the fixtures: runs of digits compare by numeric value, letters compare without regard to case, and of two names that differ only in case the lowercase one comes first. The customer rows and the insights category breakdown SHALL order items by amount in descending order and SHALL order items with equal amounts by name through the injected `NameCollator`, falling back to the Unicode scalar values of the names when the collator returns zero, matching the Swift order recorded in the fixtures. The campaign profit ranking SHALL order campaigns with equal profit by name in the same way, falling back to the UTF-8 bytes of their identifiers. The scalar values SHALL be compared one code point at a time and SHALL NOT be compared as UTF-16 code units. Production implementations SHALL be provided by the platform source sets of the shared code: the iOS implementation SHALL call the same localized standard comparison as the current Swift implementation, SHALL NOT be written in Swift, and SHALL be the ordering that the parity tests use on the `iosSimulatorArm64` target.

#### Scenario: Ordering names with numbers

- **GIVEN** the customer names `Item 10` and `Item 2` in a campaign's customer distribution
- **WHEN** a shared formula orders them with the test collator
- **THEN** `Item 2` comes before `Item 10`, matching the recorded fixture

#### Scenario: Two names that differ only in case

- **WHEN** the test collator compares `item` with `Item`
- **THEN** `item` comes first

#### Scenario: Two customers with equal totals

- **GIVEN** the customers `Bob` and `Amy` with the same total spent
- **WHEN** the shared customer rows formula orders them with the test collator
- **THEN** `Amy` comes before `Bob`, matching the recorded `customer-rows` fixture

#### Scenario: Two campaigns with equal profit

- **GIVEN** the campaigns `Item 10` and `Item 2` with the same realized gross profit
- **WHEN** the shared campaign profit ranking orders them with the test collator
- **THEN** `Item 2` comes before `Item 10`, matching the recorded `insights-stats` fixture

#### Scenario: The production ordering on iOS

- **WHEN** the parity tests of `campaign-summary`, `customer-rows` and `insights-stats` run on the `iosSimulatorArm64` target with the iOS production collator
- **THEN** every name order equals the recorded fixture

#### Scenario: Names that only their code points distinguish

- **GIVEN** a collator that returns zero for the names U+FF21 and U+1F600
- **WHEN** a shared formula orders two items with equal amounts and these names
- **THEN** U+FF21 comes first, because its code point is smaller, although its UTF-16 code unit is larger than the first code unit of U+1F600

#### Scenario: Searching for a fixed ordering rule

- **WHEN** the `commonMain` sources of the `:domain` module are searched for calls that sort by name
- **THEN** every such call takes its comparison from a `NameCollator` parameter


<!-- @trace
source: 04-kmp-domain-parity
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/CustomerRowsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/FeeEntryEditingParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/InsightsStatsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/OrderMutationParity.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/IosPlatformModule.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/androidMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.android.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/Campaign.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCode.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CustomerTier.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeCalculation.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeEntryOrigin.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemValue.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRateBase.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRounding.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FxRateSnapshot.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendar.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCustomer.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrder.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrderItem.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrdering.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameCollator.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderFeeEntry.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderSourceInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentMethodInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentReceiptStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PhotoRef.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnum.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespace.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DecimalArithmeticParity.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollator.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.ios.kt
  - shared/domain/build.gradle.kts
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/Amounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoClose.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignProfitRank.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CustomerRows.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/DashboardStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversion.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeBaseAmounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsDateRange.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsHeatmap.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LedgerReadOrder.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulas.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryResolver.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderMerging.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/QuotePricing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/RevenueAttribution.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignAutoCloseParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CustomerRowsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DashboardStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryEditingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryResolutionParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/InsightsStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderMutationParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCalendar.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/QuotePricingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RevenueAttributionParity.kt
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/customer-rows.json
  - shared/fixtures/parity/fee-entry-editing.json
  - shared/fixtures/parity/insights-stats.json
  - shared/fixtures/parity/order-mutation.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/androidHostTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.android.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifference.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCampaign.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityFixture.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityOrder.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityPaymentMethodFlags.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySerializers.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/parity-support/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.ios.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/androidHostTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalOracleTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCodeTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendarTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrderingTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/NameKeyTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnumTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifferenceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubjectTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/AppleWhitespaceTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollatorTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoCloseTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignSummaryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CustomerRowsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/DashboardStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversionTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/InsightsStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulasTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderMergingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/QuotePricingTest.kt
  - shared/domain/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorFixtureTest.kt
-->

---
### Requirement: Shared formulas compare names by canonical equivalence

Shared formulas and value transformations SHALL treat two names as the same name exactly when they are canonically equivalent in Unicode, as the Swift implementation does when it compares strings or uses them as dictionary keys. Equivalence SHALL be decided by the normalization function of the platform, so a character that the platform's own Unicode data does not decompose is compared as it is. Grouping by customer or category, aligning fee entries by name, matching payment methods and reconciliation statuses, renaming and campaign removal SHALL all use this comparison through one shared function. The names in the results SHALL keep the form in which they were given, and a group SHALL take the form of its first member.

#### Scenario: A customer name in composed and decomposed form

- **GIVEN** two orders whose customer names are the same character, written as U+304C in one and as U+304B followed by U+3099 in the other
- **WHEN** the shared customer rows formula aggregates them on either target
- **THEN** it returns one row that counts both orders and shows the name in the form of the first order

#### Scenario: A Korean syllable in three forms

- **WHEN** the shared function compares the names U+AC01, U+AC00 followed by U+11A8, and U+1100 followed by U+1161 and U+11A8 on either target
- **THEN** all three are the same name

#### Scenario: Merging fee entries whose names differ only in form

- **GIVEN** two orders that each have a fee entry with the same name, one in composed and one in decomposed form
- **WHEN** the orders are merged
- **THEN** the result has one entry for that name


<!-- @trace
source: 04-kmp-domain-parity
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/CustomerRowsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/FeeEntryEditingParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/InsightsStatsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/OrderMutationParity.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/IosPlatformModule.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/androidMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.android.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/Campaign.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCode.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CustomerTier.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeCalculation.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeEntryOrigin.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemValue.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRateBase.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRounding.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FxRateSnapshot.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendar.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCustomer.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrder.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrderItem.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrdering.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameCollator.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderFeeEntry.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderSourceInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentMethodInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentReceiptStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PhotoRef.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnum.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespace.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DecimalArithmeticParity.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollator.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.ios.kt
  - shared/domain/build.gradle.kts
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/Amounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoClose.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignProfitRank.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CustomerRows.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/DashboardStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversion.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeBaseAmounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsDateRange.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsHeatmap.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LedgerReadOrder.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulas.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryResolver.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderMerging.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/QuotePricing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/RevenueAttribution.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignAutoCloseParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CustomerRowsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DashboardStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryEditingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryResolutionParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/InsightsStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderMutationParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCalendar.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/QuotePricingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RevenueAttributionParity.kt
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/customer-rows.json
  - shared/fixtures/parity/fee-entry-editing.json
  - shared/fixtures/parity/insights-stats.json
  - shared/fixtures/parity/order-mutation.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/androidHostTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.android.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifference.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCampaign.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityFixture.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityOrder.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityPaymentMethodFlags.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySerializers.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/parity-support/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.ios.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/androidHostTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalOracleTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCodeTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendarTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrderingTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/NameKeyTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnumTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifferenceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubjectTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/AppleWhitespaceTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollatorTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoCloseTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignSummaryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CustomerRowsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/DashboardStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversionTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/InsightsStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulasTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderMergingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/QuotePricingTest.kt
  - shared/domain/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorFixtureTest.kt
-->

---
### Requirement: Order mutation and fee editing rules have recorded fixtures

The repository SHALL keep two further fixture subjects, `order-mutation` and `fee-entry-editing`, recorded from and verified against the current Swift implementation under the same rules as the other subjects. `order-mutation` SHALL cover order merging with the same payment method, with one cardless side and with two cardless sides; fee entries with the same and with different names; a merged proportional fee whose weighted rate is rounded, including one whose rate would change if the quotient were first rounded to ten decimal places; a merged proportional fee that keeps its rate because both rates are equal or only one side has a base amount; the union of campaigns and categories; the four ways of merging notes, where after trimming both notes, only the primary note, only the secondary note or neither is non-empty; the order of the merged photos; partial rebuilding; every renaming operation; campaign removal; and payment method flags, including a reconciliation status with leading and trailing spaces. Notes in its cases SHALL include leading and trailing spaces, tabs, line feeds and the ideographic space U+3000, and a note made only of such characters. `fee-entry-editing` SHALL cover combining fee entries, replacing a value from a percentage whose third decimal digit is 5 for both signs, clamping to the valid range, and rounding a negative amount with every rounding option. Inputs that the Swift implementation receives as a clock value or a closure SHALL be expressed as data in the fixture input. Shared Kotlin code SHALL remove leading and trailing whitespace only through one shared function whose character set equals the members of `CharacterSet.whitespacesAndNewlines` on iOS, and a test on the iOS target SHALL compare the two sets for every UTF-16 code unit.

#### Scenario: Recording the merge of two cardless orders

- **GIVEN** two orders whose payment methods are both listed in the case's `cardlessPaymentMethods`
- **WHEN** the `order-mutation` subject is recorded from the Swift implementation
- **THEN** the case input carries `nowEpochMillis` and `cardlessPaymentMethods`, and the expected output is the merged order that the Swift merge returns

#### Scenario: Merging notes from both orders

- **GIVEN** the primary order's note is a space, `first` and a tab, and the secondary order's note is a line feed, `second` and a space
- **WHEN** the orders are merged
- **THEN** the merged note is `first`, a line feed, `----------`, a line feed and `second`

#### Scenario: The Swift merge rule changes without re-recording

- **GIVEN** the Swift merge rule for fee entries with the same name is altered
- **WHEN** the Swift parity tests run in comparison mode
- **THEN** the `order-mutation` test fails

<!-- @trace
source: 04-kmp-domain-parity
updated: 2026-12-23
code:
  - .github/workflows/ci.yml
  - apps/ios/BuyLedgerTests/Parity/CanonicalDecimalTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibrary.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureLibraryTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityFixtureTests.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRules.swift
  - apps/ios/BuyLedgerTests/Parity/ParityInputRulesTests.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/CustomerRowsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/FeeEntryEditingParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/InsightsStatsParity.swift
  - apps/ios/BuyLedgerTests/Parity/Subjects/OrderMutationParity.swift
  - apps/ios/BuyLedgerTests/SharedBridge/SharedBridgeTests.swift
  - shared/CLAUDE.md
  - shared/README.md
  - shared/bridge/api/BuyLedgerShared.swift-api.txt
  - shared/bridge/build.gradle.kts
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/IosPlatformModule.kt
  - shared/bridge/src/iosMain/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPoints.kt
  - shared/build-logic/build.gradle.kts
  - shared/build-logic/src/main/kotlin/buyledger.parity-fixtures.gradle.kts
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSource.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureTasks.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/ParityFixtures.kt
  - shared/build-logic/src/main/kotlin/com/leoho/buyledger/buildlogic/SwiftInterface.kt
  - shared/build.gradle.kts
  - shared/core-model/build.gradle.kts
  - shared/core-model/src/androidMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.android.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/Campaign.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CampaignStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCode.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/CustomerTier.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeCalculation.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeEntryOrigin.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeItemValue.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRateBase.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FeeRounding.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/FxRateSnapshot.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendar.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCustomer.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimal.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrder.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LedgerOrderItem.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrdering.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameCollator.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderFeeEntry.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderSourceInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/OrderStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentMethodInfo.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PaymentReceiptStatus.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/PhotoRef.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnum.kt
  - shared/core-model/src/commonMain/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespace.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DecimalArithmeticParity.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollator.kt
  - shared/core-model/src/iosMain/kotlin/com/leoho/buyledger/shared/coremodel/NameKey.ios.kt
  - shared/domain/build.gradle.kts
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/Amounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoClose.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignProfitRank.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CampaignSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/CustomerRows.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/DashboardStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversion.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/FeeBaseAmounts.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsDateRange.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsHeatmap.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/InsightsStats.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/LedgerReadOrder.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderEditing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulas.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryResolver.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderMerging.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/OrderSummary.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/QuotePricing.kt
  - shared/domain/src/commonMain/kotlin/com/leoho/buyledger/shared/domain/RevenueAttribution.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignAutoCloseParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CampaignSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/CustomerRowsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/DashboardStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryEditingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/FeeEntryResolutionParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/InsightsStatsParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderMutationParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/OrderSummaryParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCalendar.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/QuotePricingParity.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/RevenueAttributionParity.kt
  - shared/fixtures/parity/README.md
  - shared/fixtures/parity/customer-rows.json
  - shared/fixtures/parity/fee-entry-editing.json
  - shared/fixtures/parity/insights-stats.json
  - shared/fixtures/parity/order-mutation.json
  - shared/gradle/libs.versions.toml
  - shared/parity-support/src/androidHostTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.android.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifference.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityCampaign.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityFixture.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityOrder.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParityPaymentMethodFlags.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySerializers.kt
  - shared/parity-support/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubject.kt
  - shared/parity-support/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/ParityNameCollator.ios.kt
  - shared/settings.gradle.kts
tests:
  - shared/bridge/src/iosTest/kotlin/com/leoho/buyledger/shared/bridge/SharedEntryPointsTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixtureSourceTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/ParityFixturesTest.kt
  - shared/build-logic/src/test/kotlin/com/leoho/buyledger/buildlogic/SwiftInterfaceTest.kt
  - shared/core-model/src/androidHostTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalOracleTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/CurrencyCodeTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerCalendarTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LedgerDecimalTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/LookupNameOrderingTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/NameKeyTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/RawValueEnumTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/coremodel/TrimmedWhitespaceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/JsonDifferenceTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorTest.kt
  - shared/core-model/src/commonTest/kotlin/com/leoho/buyledger/shared/parity/ParitySubjectTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/AppleWhitespaceTest.kt
  - shared/core-model/src/iosTest/kotlin/com/leoho/buyledger/shared/coremodel/LocalizedStandardNameCollatorTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignAutoCloseTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CampaignSummaryTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/CustomerRowsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/DashboardStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/ExchangeConversionTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/InsightsStatsTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderEditingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderFeeEntryFormulasTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/OrderMergingTest.kt
  - shared/domain/src/commonTest/kotlin/com/leoho/buyledger/shared/domain/QuotePricingTest.kt
  - shared/domain/src/iosTest/kotlin/com/leoho/buyledger/shared/parity/NaturalAsciiCollatorFixtureTest.kt
-->