//
//  SharedRowCache.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 對映過的列；共用模組的列和之前是同一個物件時，直接用上次對映好的值
///
/// 篩掉的列也保留，再出現時不必重新對映，大量資料的清單逐字搜尋時才跟得上按鍵
@MainActor
final class SharedRowCache<Source: AnyObject, Value> {

    // MARK: - Properties

    /// 對映過的列，以共用模組的列物件辨識
    private var entries: [ObjectIdentifier: Entry] = [:]

    /// `entries` 屬於第幾次建立的列
    private var generation: Int64?
}

// MARK: - Nested Types

private extension SharedRowCache {

    /// 一個對映過的列
    struct Entry {

        /// 共用模組的列；持有它，同一列之後才會拿到同一個 Swift 物件，識別值也不會被別的物件使用
        let source: Source

        /// 對映好的值
        let value: Value
    }
}

// MARK: - Internal Method

extension SharedRowCache {

    /// 開始對映一個狀態；共用模組重新建立過列時，之前對映的列全部丟棄
    ///
    /// - Parameter generation: 這個狀態是第幾次建立的列
    func prepare(for generation: Int64) {
        guard generation != self.generation else {
            return
        }
        self.generation = generation
        entries.removeAll(keepingCapacity: true)
    }

    /// 取得一列的對映結果，沒有對映過時才建立
    ///
    /// - Parameters:
    ///   - source: 共用模組的列
    ///   - makeValue: 對映一列
    /// - Returns: 對映好的值
    func value(for source: Source, makeValue: (Source) -> Value) -> Value {
        let key = ObjectIdentifier(source)
        if let entry = entries[key] {
            return entry.value
        }
        let value = makeValue(source)
        entries[key] = Entry(source: source, value: value)
        return value
    }
}
