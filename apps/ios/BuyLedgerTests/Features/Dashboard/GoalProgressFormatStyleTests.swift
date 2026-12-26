//
//  GoalProgressFormatStyleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/25.
//

import Foundation
import Testing

@testable import BuyLedger

/// `GoalProgressFormatStyle` 的單元測試，涵蓋整數百分比與目標金額的地區呈現
struct GoalProgressFormatStyleTests {

    /// 驗證進度一半、目標 80,000 時，在正體中文環境顯示「50% / $80,000」
    @Test
    func goalProgress_進度一半_顯示整數百分比與目標金額() {
        // Given
        let style = GoalProgressFormatStyle.goalProgress(
            goal: 80_000,
            locale: AppLanguage.traditionalChinese.locale
        )

        // When
        let text = style.format(50)

        // Then
        #expect(text == "50% / $80,000")
    }

    /// 驗證未設定目標時，進度與目標金額皆為零，英文環境金額前綴為 NT$
    @Test
    func goalProgress_未設定目標_顯示零() {
        // Given
        let style = GoalProgressFormatStyle.goalProgress(
            goal: 0,
            locale: AppLanguage.english.locale
        )

        // When
        let text = style.format(0)

        // Then
        #expect(text == "0% / NT$0")
    }

    /// 驗證達成目標 (百分比為 100) 時，顯示 100%，後接目標金額
    @Test
    func goalProgress_達成目標_顯示一百() {
        // Given
        let style = GoalProgressFormatStyle.goalProgress(
            goal: 1_000,
            locale: AppLanguage.traditionalChinese.locale
        )

        // When
        let text = style.format(100)

        // Then
        #expect(text == "100% / $1,000")
    }

    /// 驗證英文環境下，目標金額加上千分位並以 NT$ 為前綴，例如 NT$80,000
    @Test
    func goalProgress_英文環境_金額加上千分位() {
        // Given
        let style = GoalProgressFormatStyle.goalProgress(
            goal: 80_000,
            locale: AppLanguage.english.locale
        )

        // When
        let text = style.format(50)

        // Then
        #expect(text == "50% / NT$80,000")
    }

    /// 驗證目標金額讀不懂時顯示「—」，百分比照常顯示
    @Test
    func goalProgress_沒有目標金額_金額顯示空值符號() {
        // Given
        let style = GoalProgressFormatStyle.goalProgress(
            goal: nil,
            locale: AppLanguage.traditionalChinese.locale
        )

        // When
        let text = style.format(50)

        // Then
        #expect(text == "50% / —")
    }
}
