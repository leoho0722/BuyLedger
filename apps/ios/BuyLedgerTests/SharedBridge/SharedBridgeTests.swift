//
//  SharedBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import BuyLedgerShared
import Foundation
import KotlinStdlib
import Testing

@testable import BuyLedger

/// Swift 端呼叫共用 Kotlin 程式碼的單元測試，涵蓋介面摘要列出的每個入口函式
struct SharedBridgeTests {

    // spectra-scenario: kmp-shared-module / Calling the entry function twice
    // spectra-scenario: kmp-shared-module / The test bundle calls the entry function after the app code
    /// 驗證 App 建立全域容器後，測試端再次建立會得到失敗結果、行程不中斷，而且仍可取用全域時鐘
    ///
    /// - Note: 第一次由 App 模組呼叫，測試 bundle 若另外連結一份 Kotlin 程式碼，第二次會變成建立成功；
    ///   全域容器在同一個行程只能建立一次，相關斷言都放在這個測試
    @Test
    func initKoin_App建立後再呼叫_回傳已建立而且容器仍可使用() {
        // Given
        let referenceMilliseconds: Int64 = 1_700_000_000_000

        // When
        let results = [AppLaunchConfigurator.startSharedContainer(), initKoin()]
        let now = sharedClock().now().toEpochMilliseconds()

        // Then
        #expect(results == [.STARTED, .ALREADY_STARTED])
        #expect(now > referenceMilliseconds)
    }

    // spectra-scenario: kmp-shared-module / Two tests need different clocks
    /// 驗證兩個獨立環境各自回傳自己的固定時間
    @Test
    func makeSharedEnvironment_不同的固定時間_各自回傳自己的時間() {
        // Given
        let environments = [Int64(1_000), 2_000].map(makeSharedEnvironment(clockEpochMillis:))

        // When
        let times = environments.map { $0.clock().now().toEpochMilliseconds() }

        // Then
        #expect(times == [1_000, 2_000])
    }

    // spectra-scenario: kmp-shared-module / Normalising the canonical examples in Kotlin and Swift
    // spectra-scenario: kmp-shared-module / Normalising the canonical examples in Kotlin and Swift / shared normalisation results
    /// 驗證 Kotlin 與 Swift 的正規化結果相同，不完整的字串兩邊都沒有結果
    ///
    /// - Parameters:
    ///   - text: 十進位字串的原始寫法
    ///   - expected: 預期的正規化字串；無法讀取時為 `nil`
    @Test(arguments: [
        ("100.00", "100"),
        ("-0.50", "-0.5"),
        ("0.000", "0"),
        ("-0", "0"),
        ("1234567.891", "1234567.891"),
        ("0.0001", "0.0001"),
        ("999999999999.0001", "999999999999.0001"),
        ("1,5", nil),
    ] as [(String, String?)])
    func normalizeDecimalString_正規化範例_和Swift的結果相同(text: String, expected: String?) {
        // When
        let kotlinResult = normalizeDecimalString(value: text)
        let swiftResult = (try? CanonicalDecimal(parsing: text))?.text

        // Then
        #expect(kotlinResult == expected)
        #expect(swiftResult == expected)
    }
}
