//
//  SharedBuiltInCredentialReaderTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import ComposableArchitecture
import Testing

@testable import BuyLedger

/// `SharedBuiltInCredentialReader` 讀取內建金鑰的單元測試
struct SharedBuiltInCredentialReaderTests {

    /// 驗證有設定金鑰時交回遮蔽型別，不寫紀錄
    @Test("有設定金鑰時交回遮蔽型別，不寫紀錄")
    func read_有金鑰_交回金鑰() {
        // Given
        let records = EventLog()
        let reader = makeReader(values: ["ANTHROPIC_API_KEY": "sk-test-key"], records: records)

        // When
        let secret = reader.read(name: "ANTHROPIC_API_KEY")

        // Then
        #expect(secret?.reveal() == "sk-test-key")
        #expect(records.events == [])
    }

    /// 驗證沒有設定金鑰時記錄設定名稱並交回 `nil`
    @Test("沒有設定金鑰時記錄設定名稱並回傳 nil")
    func read_沒有金鑰_記錄後回傳nil() {
        // Given
        let records = EventLog()
        let reader = makeReader(values: [:], records: records)

        // When
        let secret = reader.read(name: "ANTHROPIC_API_KEY")

        // Then
        #expect(secret == nil)
        #expect(records.events == ["AI 總結無法啟動：ANTHROPIC_API_KEY 未注入 (xcconfig 未設定)"])
    }

    // spectra-scenario: shared-presentation-store / A built-in key in a test failure
    /// 驗證金鑰物件寫成文字時不含金鑰原文，測試失敗訊息不會帶出金鑰
    @Test("金鑰物件寫成文字時不含原文")
    func read_金鑰物件寫成文字_不含原文() {
        // Given
        let reader = makeReader(
            values: ["ANTHROPIC_API_KEY": "sk-test-key"],
            records: EventLog()
        )

        // When
        let secret = reader.read(name: "ANTHROPIC_API_KEY")
        let printed = [String(describing: secret), String(reflecting: secret)]

        // Then
        #expect(secret != nil)
        #expect(!printed.contains { $0.contains("sk-test-key") })
    }

    /// 驗證建立能力時不取用設定來源
    @Test("建立時不取用設定來源")
    func init_建立能力_不取用設定來源() {
        // Given
        let accessCount = LockIsolated(0)

        // When
        _ = SharedBuiltInCredentialReader(makeStore: {
            accessCount.withValue { $0 += 1 }
            return MockAppConfigurationStore()
        })

        // Then
        #expect(accessCount.value == 0)
    }
}

// MARK: - Private Method

private extension SharedBuiltInCredentialReaderTests {

    /// 以固定的設定值建立能力
    ///
    /// - Parameters:
    ///   - values: 設定名稱與值
    ///   - records: 收下紀錄的清單
    /// - Returns: 讀取替身設定來源的能力
    func makeReader(
        values: [String: String],
        records: EventLog
    ) -> SharedBuiltInCredentialReader {
        let store = MockAppConfigurationStore()
        store.stringResult = values
        return SharedBuiltInCredentialReader(
            makeStore: { store },
            record: { records.append($0) }
        )
    }
}
