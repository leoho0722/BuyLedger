//
//  DashboardOverviewTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `DashboardOverview` 的單元測試，涵蓋日期標題與月獲利走勢的無障礙摘要文字
struct DashboardOverviewTests {

    /// 驗證日期標題以統計採用的時區呈現計算時間，UTC 的 4 月 30 日傍晚在台北已是 5 月 1 日
    ///
    /// - Parameter scenario: App 語言、時區與預期文字
    /// - Throws: 時間無法解析或時區不存在時丟出錯誤
    @Test(
        "日期標題使用統計的時區與 App 語言",
        arguments: [
            DateTextCase(language: .traditionalChinese, timeZone: "UTC", expected: "4月30日星期四"),
            DateTextCase(
                language: .traditionalChinese,
                timeZone: "Asia/Taipei",
                expected: "5月1日星期五"
            ),
            DateTextCase(language: .english, timeZone: "Asia/Taipei", expected: "Friday, May 1"),
        ]
    )
    func dateText_統計的時區_顯示當地的日期(scenario: DateTextCase) throws {
        // Given
        let overview = makeOverview(
            calculatedAt: try Date("2026-04-30T16:30:00Z", strategy: .iso8601),
            timeZone: try #require(TimeZone(identifier: scenario.timeZone))
        )

        // When
        let text = overview.dateText(locale: scenario.language.locale)

        // Then
        #expect(text == scenario.expected)
    }

    /// 驗證不知道統計採用的時區時顯示「—」，不改用裝置的時區
    @Test("不知道時區時日期標題顯示空值符號")
    func dateText_不知道時區_顯示空值符號() {
        // Given
        let overview = makeOverview(timeZone: nil)

        // When
        let text = overview.dateText(locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(text == "—")
    }

    /// 驗證少於兩個月的走勢無法比較首尾時，`sparklineSummary` 回傳無資料的標題 key，不產生敘述
    @Test("走勢不足兩點時只顯示標題")
    func sparklineSummary_不足兩點_顯示無資料的標題鍵() {
        // Given
        let overview = makeOverview(profitTrend: [100])

        // When
        let text = overview.sparklineSummary(locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(text.key == "dashboard.overview.label.monthlyProfitTrendEmpty")
    }

    /// 驗證末點高於首點時，`sparklineSummary` 採用上升敘述 key，並帶入點數、最低與最高獲利
    @Test("末點高於首點時是上升敘述")
    func sparklineSummary_末點高於首點_顯示上升敘述() {
        // Given
        let overview = makeOverview(profitTrend: [100, 300])

        // When
        let text = overview.sparklineSummary(locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(text.key == "dashboard.overview.accessibility.trendUp")
        #expect(
            AppLanguage.traditionalChinese.resolve(text) == "月獲利走勢圖，共 2 個月，整體上升，最低 $100，最高 $300"
        )
    }

    /// 驗證末點低於首點、使用英文 locale 時，`sparklineSummary` 採用下降敘述 key，並帶入點數與最低、最高獲利
    @Test("末點低於首點時是下降敘述")
    func sparklineSummary_末點低於首點_顯示下降敘述() {
        // Given
        let overview = makeOverview(profitTrend: [300, 100])

        // When
        let text = overview.sparklineSummary(locale: AppLanguage.english.locale)

        // Then
        #expect(text.key == "dashboard.overview.accessibility.trendDown")
        #expect(
            AppLanguage.english.resolve(text)
                == "Monthly profit trend chart, 2 months in total, overall downward, lowest NT$100, highest NT$300"
        )
    }

    /// 驗證末點與首點相同時，`sparklineSummary` 採用持平敘述 key
    @Test("末點等於首點時是持平敘述")
    func sparklineSummary_末點等於首點_顯示持平敘述() {
        // Given
        let overview = makeOverview(profitTrend: [200, 200])

        // When
        let text = overview.sparklineSummary(locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(text.key == "dashboard.overview.accessibility.trendFlat")
        #expect(
            AppLanguage.traditionalChinese.resolve(text) == "月獲利走勢圖，共 2 個月，整體持平，最低 $200，最高 $200"
        )
    }
}

// MARK: - Nested Types

extension DashboardOverviewTests {

    /// 一個日期標題的測試案例
    struct DateTextCase: Sendable {

        /// App 選用的語言
        let language: AppLanguage

        /// 統計採用的時區識別碼
        let timeZone: String

        /// 預期的文字
        let expected: String
    }
}

// MARK: - Private Method

private extension DashboardOverviewTests {

    /// 建立只區分時間、時區與走勢的總覽統計，其他數值都是 0 或空的
    ///
    /// - Parameters:
    ///   - calculatedAt: 計算當時的時間
    ///   - timeZone: 計算採用的時區
    ///   - profitTrend: 各月的淨獲利
    /// - Returns: 總覽統計
    func makeOverview(
        calculatedAt: Date = TestEnvironment().fixedNow,
        timeZone: TimeZone? = .gmt,
        profitTrend: [Double] = []
    ) -> DashboardOverview {
        DashboardOverview(
            calculatedAt: calculatedAt,
            timeZone: timeZone,
            month: DashboardMonth(
                revenue: 0,
                cost: 0,
                profit: 0,
                margin: 0,
                orderCount: 0,
                revenueChange: nil,
                costChange: nil,
                profitChange: nil,
                marginChange: nil
            ),
            activeOrderCount: 0,
            goal: nil,
            profitTrend: profitTrend,
            ongoingCampaigns: [],
            recentOrders: []
        )
    }
}
