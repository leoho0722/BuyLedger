//
//  ParityFixtureTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/22.
//

import Foundation
import Testing

/// 以現行 Swift 公式與 Service 重算對照檔的每個案例，確認輸入與結果都和檔案相同
///
/// - Note: 環境變數 `BL_RECORD_PARITY_FIXTURES` 為 `1` 時先重寫對照檔再比對，平常與 CI 不寫檔
struct ParityFixtureTests {

    // MARK: - Properties

    /// repo 內的對照檔目錄
    private let library = ParityFixtureLibrary(
        directory: TestPaths.iosRoot.appending(path: "../../shared/fixtures/parity").standardized,
        isRecording: ProcessInfo.processInfo.environment["BL_RECORD_PARITY_FIXTURES"] == "1"
    )

    // spectra-scenario: financial-formula-parity / A quotient that distinguishes truncation from rounding
    // spectra-scenario: financial-formula-parity / Quotients that distinguish the scale and the tie rule
    // spectra-scenario: financial-formula-parity / Quotients that distinguish the scale and the tie rule / quotients rounded to ten decimal places
    // spectra-scenario: financial-formula-parity / Adding a small fraction to a large amount
    /// 驗證基本十進位運算的結果和對照檔相同
    @Test
    func check_decimalArithmetic_和對照檔相同() async {
        // Given
        let subject = DecimalArithmeticParity()

        // When
        let mismatch = await mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }

    /// 驗證訂單財務摘要和對照檔相同
    @Test
    func check_orderSummary_和對照檔相同() async {
        // Given
        let subject = OrderSummaryParity()

        // When
        let mismatch = await mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }

    /// 驗證費用帶入規則和對照檔相同
    @Test
    func check_feeEntryResolution_和對照檔相同() async {
        // Given
        let subject = FeeEntryResolutionParity()

        // When
        let mismatch = await mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }

    /// 驗證營收歸屬與合併結果和對照檔相同
    @Test
    func check_revenueAttribution_和對照檔相同() async {
        // Given
        let subject = RevenueAttributionParity()

        // When
        let mismatch = await mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }

    // spectra-scenario: financial-formula-parity / Name order in a fixture
    /// 驗證開團彙總和對照檔相同
    @Test
    func check_campaignSummary_和對照檔相同() async {
        // Given
        let subject = CampaignSummaryParity()

        // When
        let mismatch = await mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }

    // spectra-scenario: financial-formula-parity / A growth rate without a previous value
    /// 驗證總覽頁統計和對照檔相同
    @Test
    func check_dashboardStats_和對照檔相同() async {
        // Given
        let subject = DashboardStatsParity()

        // When
        let mismatch = await mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }

    /// 驗證分析頁統計和對照檔相同
    @Test
    func check_insightsStats_和對照檔相同() async {
        // Given
        let subject = InsightsStatsParity()

        // When
        let mismatch = await mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }

    // spectra-scenario: financial-formula-parity / An amount converted with an exchange rate
    /// 驗證報價試算和對照檔相同
    @Test
    func check_quotePricing_和對照檔相同() async {
        // Given
        let subject = QuotePricingParity()

        // When
        let mismatch = await mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }

    // spectra-scenario: financial-formula-parity / Two customers with the same total
    /// 驗證客戶列和對照檔相同
    @Test
    func check_customerRows_和對照檔相同() async {
        // Given
        let subject = CustomerRowsParity()

        // When
        let mismatch = await mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }

    /// 驗證開團自動收單和對照檔相同
    @Test
    func check_campaignAutoClose_和對照檔相同() async {
        // Given
        let subject = CampaignAutoCloseParity()

        // When
        let mismatch = await mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }

    // spectra-scenario: financial-formula-parity / Recording the merge of two cardless orders
    // spectra-scenario: financial-formula-parity / Merging notes from both orders
    /// 驗證訂單合併、覆寫欄位、改名、移除開團與套用付款方式旗標的結果和對照檔相同
    @Test
    func check_orderMutation_和對照檔相同() async {
        // Given
        let subject = OrderMutationParity()

        // When
        let mismatch = await mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }

    /// 驗證費用的合併、輸入百分比、夾限與取整和對照檔相同
    @Test
    func check_feeEntryEditing_和對照檔相同() async {
        // Given
        let subject = FeeEntryEditingParity()

        // When
        let mismatch = await mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }

    // spectra-scenario: shared-ledger-database / Creating an order with an existing identifier
    // spectra-scenario: shared-ledger-database / Saving an order whose identifier does not exist
    // spectra-scenario: shared-ledger-database / Renaming a fee item used by orders
    // spectra-scenario: shared-ledger-database / Orders with the same date
    /// 驗證三個 Service 的回傳內容與寫入後的帳本和對照檔相同
    @Test
    func check_repositoryScenarios_和對照檔相同() async {
        // Given
        let subject = RepositoryScenariosParity()

        // When
        let mismatch = await mismatch(in: subject)

        // Then
        #expect(mismatch == nil)
    }
}

// MARK: - Private Method

private extension ParityFixtureTests {

    /// 重算一個主題並和對照檔比對
    ///
    /// - Parameter subject: 要檢查的主題
    /// - Returns: 第一項不符或無法檢查的原因；全部相同時為 `nil`
    func mismatch(in subject: some ParitySubjectProtocol) async -> ParityFixtureError? {
        do {
            try await library.check(subject)
            return nil
        } catch {
            return error
        }
    }
}
