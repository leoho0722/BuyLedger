//
//  SwiftExportValueTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import BuyLedgerShared
import BuyLedgerSharedInteropProbe
import CryptoKit
import Foundation
import KotlinStdlib
import Testing

@testable import BuyLedger

/// 型別對應，以及字串、二進位內容與大量資料在 Swift 與 Kotlin 之間的傳遞
///
/// - Note: 結果記錄在 `shared/README.md` 的「Swift Export 互通實測」
struct SwiftExportValueTests {

    /// 驗證整數、布林、可為 `nil` 的值、列舉與清單都對應到 Swift 的型別
    ///
    /// - Parameters:
    ///   - hasOptionalValues: 可為 `nil` 的欄位是否有值
    ///   - note: 預期的文字
    ///   - optionalCount: 預期的整數
    @Test(arguments: [(true, "備註", Int64.min), (false, nil, nil)] as [(Bool, String?, Int64?)])
    func typeMapping_各種欄位_對應到Swift的型別(
        hasOptionalValues: Bool,
        note: String?,
        optionalCount: Int64?
    ) {
        // Given
        let probe = makeValueProbe()

        // When
        let record = probe.makeRecord(id: "a", hasOptionalValues: hasOptionalValues)

        // Then
        #expect(record.id == "a")
        #expect(record.count == Int64.max)
        #expect(record.position == Int32.min)
        #expect(record.isPaid)
        #expect(record.note == note)
        #expect(record.optionalCount == optionalCount)
        #expect(record.kind == .SECOND)
        #expect(record.tags == ["a", "b"])
    }

    /// 驗證其他模組宣告的 data class 可以由 Swift 建立，內容相同時相等而且雜湊相同
    @Test
    func dataClass_Swift建立相同內容_和Kotlin建立的相等() {
        // Given
        let probe = makeValueProbe()
        let kotlinRecord = probe.makeRecord(id: "a", hasOptionalValues: true)

        // When
        let swiftRecord = SharedInteropProbe.ProbeRecord(
            id: "a",
            count: .max,
            position: .min,
            isPaid: true,
            note: "備註",
            optionalCount: .min,
            kind: .SECOND,
            tags: ["a", "b"]
        )

        // Then
        #expect(swiftRecord == kotlinRecord)
        #expect(swiftRecord.hashValue == kotlinRecord.hashValue)
        #expect(swiftRecord != probe.makeRecord(id: "a", hasOptionalValues: false))
    }

    /// 驗證 sealed 型別可以用 `switch` 列出所有情況並取出內容
    @Test
    func sealed_三種結果_可以窮舉並取出內容() {
        // Given
        let outcomes = makeValueProbe().makeOutcomes()

        // When
        let descriptions = outcomes.map { outcome in
            switch outcome.sealedType() {
            case .empty:
                "empty"

            case .loaded(let loaded):
                "loaded-\(loaded.value.records.map(\.id).joined())"

            case .failed(let failed):
                "failed-\(failed.value.message)"
            }
        }

        // Then
        #expect(descriptions == ["empty", "loaded-1", "failed-failed"])
    }

    /// 驗證列舉可以列出所有情況，名稱與順序和 Kotlin 相同
    @Test
    func enumMapping_所有情況_名稱與順序和Kotlin相同() {
        // Given
        let names = ["FIRST", "SECOND"]

        // When
        let kinds = SharedInteropProbe.ProbeKind.allCases

        // Then
        #expect(kinds.map(\.description) == names)
        #expect(kinds.map(\.rawValue) == [0, 1])
        #expect(SharedInteropProbe.ProbeKind("SECOND") == .SECOND)
    }

    /// 驗證字串來回之後位元組相同，沒有被正規化
    ///
    /// - Parameter text: 要傳遞的字串
    @Test(arguments: ["👩‍👩‍👧‍👦", "𠮷", "か\u{3099}", "が", "\u{1}\t\n"])
    func stringRoundTrip_特殊字元_位元組相同(text: String) {
        // Given
        let probe = makeValueProbe()

        // When
        let result = probe.echo(text: text)

        // Then
        #expect(Array(result.utf8) == Array(text.utf8))
    }

    // spectra-scenario: swift-export-interop / Swift hands a new photo to Kotlin
    /// 驗證 Swift 寫好的檔案由 Kotlin 依路徑讀取，大小與雜湊相同，並輸出耗時
    @Test
    func binaryTransfer_以路徑交接500KB檔案_內容相同() throws {
        // Given
        let content = Data((0..<500_000).map { UInt8(truncatingIfNeeded: $0) })
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        var result: SharedInteropProbe.ProbeFile?

        // When
        let duration = try ContinuousClock().measure {
            try content.write(to: file)
            result = makeValueProbe().describeFile(path: file.path(percentEncoded: false))
        }

        // Then
        let hash = SHA256.hash(data: content).map { String(format: "%02x", $0) }.joined()
        #expect(result == SharedInteropProbe.ProbeFile(byteCount: 500_000, sha256: hash))
        print("以路徑交接 500 KB：\(duration)")
    }

    /// 驗證 Kotlin 的位元組陣列在 Swift 可以逐一讀取，也可以傳回 Kotlin
    @Test
    func binaryTransfer_Kotlin的位元組陣列_可以逐一讀取並傳回() {
        // Given
        let probe = makeValueProbe()

        // When
        let bytes = probe.makeBytes()
        let contents = (0..<bytes.size).map { bytes[$0] }

        // Then
        #expect(contents == [1, 2, 3])
        #expect(probe.countBytes(bytes: bytes) == 3)
    }

    /// 驗證 Swift 可以把 `NSData` 直接傳入 Kotlin
    @Test
    func binaryTransfer_NSData_Kotlin收到內容() {
        // Given
        let data = NSData(data: Data([1, 2]))

        // When
        let count = makeValueProbe().countData(data: data)

        // Then
        #expect(count == 2)
    }

    /// 驗證 5,000 筆訂單在兩個方向都完整傳遞，並輸出各五次耗時的中位數
    @Test
    func collectionCopyCost_五千筆訂單_兩個方向都完整傳遞() {
        // Given
        let probe = makeValueProbe()
        let orderCount = 5_000
        let clock = ContinuousClock()
        var kotlinOrders: [SharedInteropProbe.ProbeOrder] = []
        var swiftOrders: [SharedInteropProbe.ProbeOrder] = []
        var itemCount: Int32 = 0

        // When
        let toSwift = (1...5).map { _ in
            clock.measure { kotlinOrders = probe.makeOrders(count: Int32(orderCount)) }
        }
        let toKotlin = (1...5).map { _ in
            clock.measure {
                swiftOrders = (0..<orderCount).map(makeOrder(index:))
                itemCount = probe.countItems(orders: swiftOrders)
            }
        }

        // Then
        #expect(kotlinOrders == swiftOrders)
        #expect(itemCount == 15_000)
        print("Kotlin 傳到 Swift 5,000 筆：\(toSwift.sorted()[2])")
        print("Swift 建立並傳到 Kotlin 5,000 筆：\(toKotlin.sorted()[2])")
    }
}

// MARK: - Private Method

private extension SwiftExportValueTests {

    /// 建立和 Kotlin 的 `makeOrders` 內容相同的訂單
    ///
    /// - Parameter index: 第幾筆
    /// - Returns: 訂單
    func makeOrder(index: Int) -> SharedInteropProbe.ProbeOrder {
        SharedInteropProbe.ProbeOrder(
            id: "order-\(index)",
            customer: "customer-\(index)",
            status: "status",
            currency: "JPY",
            dateMillis: Int64(index),
            items: (0..<3).map {
                SharedInteropProbe.ProbeOrderItem(
                    id: "item-\(index)-\($0)",
                    name: "item",
                    quantity: Int32($0),
                    unitPrice: "1234.5"
                )
            },
            itemCost: "1234.5",
            domesticShipping: "60",
            internationalShipping: "0",
            foreignDomesticShipping: "0",
            chargedAmount: "2000",
            cardlessDeductionAmount: "0",
            cardlessSupplementAmount: "0",
            orderSource: "source",
            categories: ["category"],
            paymentMethod: "method",
            notes: "",
            reconciliationStatus: "status",
            campaignNames: ["campaign"],
            paymentReceiptStatus: "status",
            photoHashes: [],
            mergedSourceIds: []
        )
    }
}
