//
//  LedgerContentWriterBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedDebugSupport
import BuyLedgerSharedPresentation
import Foundation
import KotlinCoroutineSupport
import Testing

@testable import BuyLedger

#if DEBUG

/// 從 Swift 使用測試寫入與讀回照片的單元測試，每種結果至少一次
struct LedgerContentWriterBridgeTests {

    /// 驗證寫入的內容讀得到，已經建立的 Store 也收到變更
    ///
    /// - Throws: 建立資料庫、寫入或讀取失敗時丟出錯誤
    @Test("寫入之後讀得到，已經建立的 Store 收到變更", .timeLimit(.hangLimit))
    func makeLedgerContentWriter_寫入主檔_讀得到且Store收到變更() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let facade = environment.object.makeLookupManagementStore(kind: .CATEGORY)
            let writer = KotlinReference(makeLedgerContentWriter(environment: environment.object))

            // When
            let result = try await writer.object.putCategory(name: "Bag")
            var receivedNames: [String] = []
            for try await state in facade.state.asAsyncSequence() {
                receivedNames = LookupManagementViewState(state).names
                if !receivedNames.isEmpty {
                    break
                }
            }
            facade.close()
            let read = try await environment.object.lookupLedger().fetchCatalog()

            // Then
            guard case .written = result.sealedType() else {
                Issue.record("沒有寫入：\(result)")
                return
            }
            #expect(receivedNames == ["Bag"])
            #expect(read.catalog.categories == ["Bag"])
        }
    }

    /// 驗證讀不懂的金額不寫入，並以結果回報原因
    ///
    /// - Throws: 建立資料庫、呼叫共用物件或讀取失敗時丟出錯誤
    @Test("讀不懂的內容不寫入並回報原因")
    func makeLedgerContentWriter_讀不懂的金額_不寫入並回報原因() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let writer = KotlinReference(makeLedgerContentWriter(environment: environment.object))

            // When
            let result = try await writer.object.putOrder(
                order: .fixture(id: "A1", chargedAmount: "abc"),
                stagedPhotoPaths: []
            )
            let read = try await environment.object.orderLedger().fetchOrders()

            // Then
            guard case .failed(let failed) = result.sealedType(),
                  case .loaded(let orders) = read.sealedType() else {
                Issue.record("有一個操作的結果不是預期的種類")
                return
            }
            #expect(!failed.value.reason.isEmpty)
            #expect(orders.value.orders.isEmpty)
        }
    }

    /// 驗證照片依顯示的順序讀回，照片檔不見時以結果回報原因
    ///
    /// - Throws: 建立資料庫、寫入、讀取或刪除檔案失敗時丟出錯誤
    @Test("照片依序讀回，照片檔不見時回報原因")
    func makeLedgerPhotoReader_有照片與照片檔不見_依序讀回或回報原因() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let reader = KotlinReference(makeLedgerPhotoReader(environment: environment.object))
            let writer = SharedContentTestWriter(environment: environment)
            let photos = [Data([2, 2]), Data([1])]
            let directoryURL = URL(filePath: environment.object.photoStagingDirectory())
            let stagedPhotoPaths = try ["b", "a"].enumerated().map { index, name in
                let fileURL = directoryURL.appending(path: name)
                try photos[index].write(to: fileURL)
                return fileURL.path
            }
            try await writer.write { writer in
                try await writer.object.putOrder(
                    order: .fixture(id: "A1"),
                    stagedPhotoPaths: stagedPhotoPaths
                )
            }

            // When
            let read = try await reader.object.readPhotoPaths(orderId: "A1")
            guard case .loaded(let loaded) = read.sealedType() else {
                Issue.record("讀不到剛寫入的照片：\(read)")
                return
            }
            let paths = loaded.value.paths
            let contents = try paths.map { try Data(contentsOf: URL(filePath: $0)) }
            try FileManager.default.removeItem(atPath: #require(paths.first))
            let readAfterRemoval = try await reader.object.readPhotoPaths(orderId: "A1")

            // Then
            #expect(contents == photos)
            guard case .failed(let failed) = readAfterRemoval.sealedType() else {
                Issue.record("照片檔不見時沒有回報失敗：\(readAfterRemoval)")
                return
            }
            #expect(!failed.value.reason.isEmpty)
        }
    }
}

#endif
