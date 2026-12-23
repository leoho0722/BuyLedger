//
//  SwiftExportLifetimeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import BuyLedgerShared
import BuyLedgerSharedInteropProbe
import KotlinRuntime
import Testing

@testable import BuyLedger

/// Swift 與 Kotlin 之間傳遞的物件，在兩邊都用完之後的釋放
///
/// - Note: 結果與 Kotlin 2.5.0 需要的修正記錄在 `shared/README.md`；物件沒有釋放時，
///   等待釋放的測試在時間上限記錄失敗並結束
@Suite(.timeLimit(.minutes(1)))
struct SwiftExportLifetimeTests {

    // spectra-scenario: swift-export-interop / Swift keeps a Kotlin object
    /// 驗證 Swift 持有 Kotlin 物件時不會被回收，用完之後會釋放
    @Test
    func lifetime_Swift用完Kotlin物件_回收後釋放() {
        // Given
        let probe = makeLifetimeProbe()

        // When
        let countWhileUsed = autoreleasepool {
            let created = probe.replaceCurrent()
            let current = probe.current.value
            probe.clearCurrent()
            #expect(created === current)
            return withExtendedLifetime(created) { probe.liveObjectCount() }
        }

        // Then
        #expect(countWhileUsed == 1)
        #expect(probe.liveObjectCount() == 0)
    }

    // spectra-scenario: swift-export-interop / Swift reads a state repeatedly
    /// 驗證 Swift 每次都讀取更新後的狀態，舊的狀態會釋放
    @Test
    func lifetime_反覆讀取狀態_只留下目前的狀態() {
        // Given
        let probe = makeLifetimeProbe()

        // When
        for index in 0..<10 {
            autoreleasepool {
                _ = probe.replaceCurrent()
                #expect(probe.current.value?.index == Int32(index))
            }
        }

        // Then
        #expect(probe.liveObjectCount() == 1)
    }

    // spectra-scenario: swift-export-interop / Kotlin has finished with a Swift implementation
    /// 驗證 Kotlin 呼叫過同步與 `suspend` 成員的 Swift 物件，在 Kotlin 不再使用並回收後釋放
    @Test
    func lifetime_Kotlin用完Swift物件_回收後釋放() async throws {
        // Given
        let probe = KotlinReference(makePlatformProbe())
        let release = Signal()

        // When
        do {
            let platform = ReleasablePlatform(release: release)
            _ = try await probe.object.readInBackground(platform: platform, key: "a")
            _ = try await probe.object.loadInBackground(platform: platform, key: "a")
        }
        makeLifetimeProbe().collectGarbage()

        // Then
        await release.wait()
    }
}

// MARK: - Nested Types

private extension SwiftExportLifetimeTests {

    /// 釋放時送出訊號的 Swift 實作
    final class ReleasablePlatform:
        KotlinBase, SharedInteropProbe.ProbeSyncPlatform, SharedInteropProbe.ProbeSuspendPlatform
    {

        /// 釋放時送出的訊號
        private let release: Signal

        /// 建立實作
        ///
        /// - Parameter release: 釋放時送出的訊號
        init(release: Signal) {
            self.release = release
            super.init()
        }

        deinit {
            release.send()
        }

        /// 沒有內容
        ///
        /// - Parameter key: 要讀取的鍵
        /// - Returns: 一律為 `nil`
        func read(key: String) -> String? {
            nil
        }

        /// 回傳鍵本身
        ///
        /// - Parameter key: 要載入的鍵
        /// - Returns: `key`
        func load(key: String) async throws -> String {
            key
        }
    }
}
