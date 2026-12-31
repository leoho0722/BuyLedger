//
//  LedgerRecordComparison.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/31.
//

/// 逐筆比對 SwiftData 與共用資料庫的內容
struct LedgerRecordComparison {

    // MARK: - Properties

    /// SwiftData 的內容
    let legacy: LedgerDifference.Side

    /// 共用資料庫的內容
    let shared: LedgerDifference.Side
}

// MARK: - Nested Types

private extension LedgerRecordComparison {

    /// 等待配對的一筆紀錄
    struct Entry {

        /// 這一筆的雜湊
        let sha256: String

        /// 在這個種類內的位置，從 1 開始
        let position: Int

        /// 在鍵相同的紀錄中是第幾筆，從 0 開始
        let occurrence: Int
    }
}

// MARK: - Internal Method

extension LedgerRecordComparison {

    /// 找出兩邊的差異
    ///
    /// 同一個鍵可以有多筆紀錄：先消掉內容相同的，剩下的依順序配對成內容不同，多出來的算只有一邊有
    ///
    /// - Returns: 依種類再依鍵排序的差異，兩邊相同時是空的
    /// - Throws: 逐筆雜湊不同卻找不出不同的欄位時丟出 `.failed(diagnosticCode:)`
    func findDifferences() throws(SharedLedgerError) -> [LedgerDifference] {
        var differences: [LedgerDifference] = []
        for entity in DatasetEntity.allCases {
            let legacyEntries = entries(of: entity, in: legacy)
            let sharedEntries = entries(of: entity, in: shared)
            for key in Set(legacyEntries.keys).union(sharedEntries.keys).sorted() {
                let rest = removingEqualEntries(legacyEntries[key] ?? [], sharedEntries[key] ?? [])
                for (legacyEntry, sharedEntry) in zip(rest.legacy, rest.shared) {
                    let fieldNames = try differingFieldNames(
                        legacy.fieldHashes(entity, key),
                        at: legacyEntry.occurrence,
                        shared.fieldHashes(entity, key),
                        at: sharedEntry.occurrence
                    )
                    differences.append(
                        LedgerDifference(
                            entity: entity,
                            key: key,
                            kind: .changed(fieldNames: fieldNames),
                            position: legacyEntry.position
                        )
                    )
                }
                differences += rest.legacy.dropFirst(rest.shared.count).map { entry in
                    LedgerDifference(
                        entity: entity,
                        key: key,
                        kind: .onlyInLegacy,
                        position: entry.position
                    )
                }
                differences += rest.shared.dropFirst(rest.legacy.count).map { entry in
                    LedgerDifference(
                        entity: entity,
                        key: key,
                        kind: .onlyInShared,
                        position: entry.position
                    )
                }
            }
        }
        return differences
    }
}

// MARK: - Private Method

private extension LedgerRecordComparison {

    /// 一種紀錄依鍵分組，同鍵的紀錄維持原本的順序
    ///
    /// - Parameters:
    ///   - entity: 紀錄種類
    ///   - side: 比對的其中一邊
    /// - Returns: 每個鍵的紀錄
    func entries(
        of entity: DatasetEntity,
        in side: LedgerDifference.Side
    ) -> [LedgerDifference.Key: [Entry]] {
        let records = side.records
            .filter { $0.entity == entity }
            .map { (key: LedgerDifference.Key($0.key), sha256: $0.sha256) }
            .sorted { lhs, rhs in
                lhs.key < rhs.key
            }
        return Dictionary(grouping: records.enumerated(), by: \.element.key)
            .mapValues { group in
                group.enumerated().map { occurrence, record in
                    Entry(
                        sha256: record.element.sha256,
                        position: record.offset + 1,
                        occurrence: occurrence
                    )
                }
            }
    }

    /// 消掉兩邊雜湊相同的紀錄，一筆只消掉一筆
    ///
    /// - Parameters:
    ///   - legacy: SwiftData 中同一個鍵的紀錄
    ///   - shared: 共用資料庫中同一個鍵的紀錄
    /// - Returns: 兩邊各自剩下的紀錄，順序不變
    func removingEqualEntries(
        _ legacy: [Entry],
        _ shared: [Entry]
    ) -> (legacy: [Entry], shared: [Entry]) {
        var sharedRest = shared
        let legacyRest = legacy.filter { entry in
            guard let index = sharedRest.firstIndex(where: { $0.sha256 == entry.sha256 }) else {
                return true
            }
            sharedRest.remove(at: index)
            return false
        }
        return (legacyRest, sharedRest)
    }

    /// 找出一對紀錄不同的欄位
    ///
    /// - Parameters:
    ///   - legacyRecords: SwiftData 中同一個鍵的每一筆的欄位雜湊
    ///   - legacyIndex: SwiftData 的紀錄是第幾筆
    ///   - sharedRecords: 共用資料庫中同一個鍵的每一筆的欄位雜湊
    ///   - sharedIndex: 共用資料庫的紀錄是第幾筆
    /// - Returns: 不同的欄位名稱，依資料集的固定順序
    /// - Throws: 缺少紀錄、兩邊的欄位不一致，或每個欄位都相同時丟出 `.failed(diagnosticCode:)`
    func differingFieldNames(
        _ legacyRecords: [[LedgerDifference.FieldHash]],
        at legacyIndex: Int,
        _ sharedRecords: [[LedgerDifference.FieldHash]],
        at sharedIndex: Int
    ) throws(SharedLedgerError) -> [String] {
        guard legacyRecords.indices.contains(legacyIndex),
              sharedRecords.indices.contains(sharedIndex) else {
            throw .failed(diagnosticCode: "fieldHashesMissing")
        }
        let legacyFields = legacyRecords[legacyIndex]
        let sharedFields = sharedRecords[sharedIndex]
        guard legacyFields.map(\.name) == sharedFields.map(\.name) else {
            throw .failed(diagnosticCode: "fieldNamesMismatch")
        }

        let fieldNames = zip(legacyFields, sharedFields)
            .filter { legacyField, sharedField in
                legacyField.sha256 != sharedField.sha256
            }
            .map { legacyField, _ in
                legacyField.name
            }
        guard !fieldNames.isEmpty else {
            throw .failed(diagnosticCode: "fieldHashesMismatch")
        }
        return fieldNames
    }
}
