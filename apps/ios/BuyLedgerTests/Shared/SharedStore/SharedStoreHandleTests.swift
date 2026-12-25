//
//  SharedStoreHandleTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

@testable import BuyLedger

/// `SharedStoreHandle` 的單元測試，確認關閉前先取完輸出、只關閉一次，以及釋放時的保底
@MainActor
struct SharedStoreHandleTests {

    /// 驗證關閉前先取走等待中的輸出
    @Test("關閉前先取完還沒取走的輸出")
    func close_有還沒取走的輸出_先取完再關閉() {
        // Given
        let mock = MockSharedStore()
        let handle = SharedStoreHandle(source: mock.source)
        mock.emit("已儲存")
        mock.emit("Amy")

        // When
        let outputs = handle.close()

        // Then
        #expect(outputs == ["已儲存", "Amy"])
        #expect(handle.isClosed)
        #expect(handle.host.isClosed)
        #expect(mock.closeCount == 1)
    }

    /// 驗證父層移除元素之後畫面不再取走輸出，留給 `close()`
    @Test("父層移除元素之後輸出留給 close")
    func deliverOutputs_父層已移除元素_留給close() {
        // Given
        let mock = MockSharedStore()
        let handle = SharedStoreHandle(source: mock.source)
        var delivered: [String] = []
        mock.emit("Amy")
        handle.deliverOutputs(to: { delivered.append($0) })
        mock.emit("Bo")

        // When
        handle.detach()
        handle.deliverOutputs(to: { delivered.append($0) })

        // Then
        #expect(delivered == ["Amy"])
        #expect(handle.close() == ["Bo"])
    }

    /// 驗證處理第一個輸出時就移除元素，其餘輸出依序留給 `close()`
    @Test("處理輸出的途中移除元素時其餘留給 close")
    func deliverOutputs_處理第一個輸出時移除元素_其餘留給close() {
        // Given
        let mock = MockSharedStore()
        let handle = SharedStoreHandle(source: mock.source)
        var delivered: [String] = []
        mock.emit("Amy")
        mock.emit("Bo")

        // When
        handle.deliverOutputs { output in
            delivered.append(output)
            handle.detach()
            mock.emit("Cat")
        }

        // Then
        #expect(delivered == ["Amy"])
        #expect(handle.close() == ["Bo", "Cat"])
    }

    /// 驗證第二次關閉回傳空清單，不再關閉 Store
    @Test("重複關閉回傳空清單且只關閉一次")
    func close_重複呼叫_回傳空清單且只關閉一次() {
        // Given
        let mock = MockSharedStore()
        let handle = SharedStoreHandle(source: mock.source)
        mock.emit("Amy")
        _ = handle.close()

        // When
        let outputs = handle.close()

        // Then
        #expect(outputs.isEmpty)
        #expect(mock.closeCount == 1)
    }

    /// 驗證沒有關閉就釋放時由 `isolated deinit` 關閉一次
    @Test("沒有關閉就釋放時在釋放時關閉一次", .timeLimit(.minutes(1)))
    func deinit_沒有關閉就釋放_關閉一次() async {
        // Given
        let mock = MockSharedStore()

        // When
        do {
            let handle = SharedStoreHandle(source: mock.source)
            #expect(!handle.isClosed)
        }
        await mock.closed.wait()

        // Then
        #expect(mock.closeCount == 1)
    }

    /// 驗證已經關閉的 handle 釋放時不再關閉
    @Test("已經關閉的 handle 釋放時不再關閉")
    func deinit_已經關閉_不再關閉() {
        // Given
        let mock = MockSharedStore()

        // When
        do {
            let handle = SharedStoreHandle(source: mock.source)
            _ = handle.close()
        }

        // Then
        #expect(mock.closeCount == 1)
    }

    /// 驗證相等只看是不是同一個實例，同一個 Store 的兩個 handle 不相等
    @Test("同一個實例才相等")
    func equality_同一個Store的兩個handle_不相等() {
        // Given
        let mock = MockSharedStore()
        let first = SharedStoreHandle(source: mock.source)
        let second = SharedStoreHandle(source: mock.source)

        // When
        let isSame = first == first
        let isDifferent = first != second

        // Then
        #expect(isSame)
        #expect(isDifferent)
        #expect(first.id != second.id)
    }

    /// 驗證雜湊依實例決定，導覽路徑的元素帶著 handle 時不會把兩個 Store 當成同一個
    @Test("同一個實例的雜湊相同，不同實例在集合裡各算一個")
    func hash_同一個Store的兩個handle_集合裡各算一個() {
        // Given
        let mock = MockSharedStore()
        let first = SharedStoreHandle(source: mock.source)
        let second = SharedStoreHandle(source: mock.source)

        // When
        let handles: Set = [first, second, first]

        // Then
        #expect(handles.count == 2)
        #expect(handles.contains(first))
        #expect(handles.contains(second))
    }
}
