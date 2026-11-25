//
//  DashboardFeatureSparklineSummaryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `DashboardFeature` 的單元測試，涵蓋月獲利走勢的無障礙摘要文字
struct DashboardFeatureSparklineSummaryTests {

    /// 驗證少於兩個月的走勢無法比較首尾時，`sparklineSummary` 回傳無資料的標題 key，不產生敘述
    @Test
    func sparklineSummary_不足兩點_顯示無資料的標題鍵() {
        // Given
        let state = DashboardFeature.State()
        let points: [Double] = [100]

        // When
        let text = state.sparklineSummary(points, locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(text.key == "dashboard.overview.label.monthlyProfitTrend")
    }

    /// 驗證末點高於首點時，`sparklineSummary` 採用上升敘述 key，並帶入點數、最低與最高獲利
    @Test
    func sparklineSummary_末點高於首點_顯示上升敘述() {
        // Given
        let state = DashboardFeature.State()
        let points: [Double] = [100, 300]

        // When
        let text = state.sparklineSummary(points, locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(text.key == "dashboard.overview.accessibility.trendUp")
        #expect(
            AppLanguage.traditionalChinese.resolve(text) == "月獲利走勢圖，共 2 個月，整體上升，最低 $100，最高 $300"
        )
    }

    /// 驗證末點低於首點、使用英文 locale 時，`sparklineSummary` 採用下降敘述 key，並帶入點數與最低、最高獲利
    @Test
    func sparklineSummary_末點低於首點_顯示下降敘述() {
        // Given
        let state = DashboardFeature.State()
        let points: [Double] = [300, 100]

        // When
        let text = state.sparklineSummary(points, locale: AppLanguage.english.locale)

        // Then
        #expect(text.key == "dashboard.overview.accessibility.trendDown")
        #expect(
            AppLanguage.english.resolve(text)
                == "Monthly profit trend chart, 2 months in total, overall downward, lowest NT$100, highest NT$300"
        )
    }

    /// 驗證末點與首點相同時，`sparklineSummary` 採用持平敘述 key
    @Test
    func sparklineSummary_末點等於首點_顯示持平敘述() {
        // Given
        let state = DashboardFeature.State()
        let points: [Double] = [200, 200]

        // When
        let text = state.sparklineSummary(points, locale: AppLanguage.traditionalChinese.locale)

        // Then
        #expect(text.key == "dashboard.overview.accessibility.trendFlat")
        #expect(
            AppLanguage.traditionalChinese.resolve(text) == "月獲利走勢圖，共 2 個月，整體持平，最低 $200，最高 $200"
        )
    }
}
