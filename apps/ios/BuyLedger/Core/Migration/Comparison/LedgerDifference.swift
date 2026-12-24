//
//  LedgerDifference.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData
import Foundation

/// SwiftData 與共用資料庫之間的一筆差異，只有種類、鍵、位置與欄位名稱，不含其他內容
struct LedgerDifference: Equatable, Sendable {

    // MARK: - Properties

    /// 紀錄種類
    let entity: DatasetEntity

    /// 紀錄的鍵；主檔的鍵是使用者輸入的名稱，不可以寫進問題紀錄
    let key: Key

    /// 差異的樣子
    let kind: Kind

    /// 在這個種類內依鍵排序後的位置，從 1 開始；只有共用資料庫有的紀錄取共用資料庫的位置，其餘取 SwiftData 的位置
    let position: Int
}

// MARK: - Nested Types

extension LedgerDifference {

    /// 紀錄的鍵，依 UTF-8 位元組比較；Swift 的字串比較會把不同的 Unicode 寫法視為相同
    struct Key: Comparable, Hashable, Sendable {

        /// 鍵的 UTF-8 位元組
        private let bytes: [UInt8]

        /// 鍵的文字，見 `DatasetLine.key`
        var text: String {
            String(decoding: bytes, as: UTF8.self)
        }

        /// 以文字建立
        ///
        /// - Parameter text: 鍵的文字
        init(_ text: String) {
            bytes = Array(text.utf8)
        }

        /// 依位元組判斷先後，和資料集的順序相同
        ///
        /// - Parameters:
        ///   - lhs: 左邊的鍵
        ///   - rhs: 右邊的鍵
        /// - Returns: 左邊排在前面時為 `true`
        static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.bytes.lexicographicallyPrecedes(rhs.bytes)
        }
    }

    /// 差異的樣子
    enum Kind: Equatable, Sendable {

        /// 只有 SwiftData 有
        case onlyInLegacy

        /// 只有共用資料庫有
        case onlyInShared

        /// 兩邊都有，但內容不同
        ///
        /// - Parameter fieldNames: 不同的欄位，依資料集的固定順序
        case changed(fieldNames: [String])
    }

    /// 一個欄位的雜湊
    struct FieldHash: Equatable, Sendable {

        /// 欄位名稱
        let name: String

        /// 欄位的值在資料集中那一段 JSON 的 SHA-256，小寫十六進位
        let sha256: String
    }

    /// 比對的其中一邊
    struct Side {

        /// 每一筆紀錄的雜湊
        let records: [LedgerDatasetReport.Record]

        /// 取得鍵相同的每一筆紀錄的欄位雜湊，順序和 `records` 中同鍵的紀錄相同
        let fieldHashes: (DatasetEntity, Key) -> [[FieldHash]]
    }
}

private extension LedgerDifference {

    /// 只有一邊有這筆紀錄時，寫進問題紀錄的代碼
    enum MissingCode: String {

        /// 共用資料庫沒有
        case missingInShared

        /// SwiftData 沒有
        case missingInSource
    }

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

// MARK: - Init

/// 由兩個資料庫的內容建立；寫在 extension 才能保留合成的 memberwise init
extension LedgerDifference.Side {

    /// 以讀出的 SwiftData 帳本建立
    ///
    /// - Parameters:
    ///   - snapshot: SwiftData 的帳本，訂單已經填好照片的雜湊
    ///   - records: 這份帳本的逐筆雜湊
    init(legacy snapshot: LegacyLedgerSnapshot, records: [LedgerDatasetReport.Record]) {
        let linesByEntity = Dictionary(
            grouping: LedgerDatasetChecksum(snapshot: snapshot).lines(),
            by: \.entity
        )
            .mapValues { lines in
                Dictionary(grouping: lines) { line in
                    LedgerDifference.Key(line.key)
                }
            }

        self.init(
            records: records,
            fieldHashes: { entity, key in
                let lines = linesByEntity[entity]?[key] ?? []
                return lines.map { line in
                    line.fields.map { name, value in
                        LedgerDifference.FieldHash(
                            name: name,
                            sha256: Data(value.json.utf8).sha256
                        )
                    }
                }
            }
        )
    }

    /// 以共用資料庫的快照建立
    ///
    /// - Parameters:
    ///   - snapshot: 共用資料庫的快照
    ///   - records: 這份快照的逐筆雜湊；計算時不可以帶入毀損的照片，否則會少了那些訂單
    /// - Throws: 有不認得的紀錄種類時丟出 `.failed(diagnosticCode:)`
    init(
        shared snapshot: KotlinReference<SharedData.LedgerSnapshot>,
        records: [SharedData.RawRecordHash]
    ) throws(SharedLedgerError) {
        let convertedRecords = try records.map { record throws(SharedLedgerError) in
            guard let entity = DatasetEntity(rawValue: record.entity) else {
                throw .failed(diagnosticCode: "unknownRecordEntity")
            }
            return LedgerDatasetReport.Record(
                entity: entity,
                key: record.key,
                sha256: record.sha256
            )
        }

        self.init(
            records: convertedRecords,
            fieldHashes: { entity, key in
                // 讀過的 Kotlin 物件要等 autorelease pool 清空才釋放
                autoreleasepool {
                    snapshot.object.fieldHashes(entity: entity.rawValue, key: key.text)
                        .map { record in
                            record.fields.map { field in
                                LedgerDifference.FieldHash(name: field.name, sha256: field.sha256)
                            }
                        }
                }
            }
        )
    }
}

// MARK: - Computed Properties

extension LedgerDifference {

    /// 寫進問題紀錄的編號；主檔的鍵是使用者輸入的名稱，以 `#<位置>` 代替
    var reference: String {
        entity.hasIdentifier ? key.text : "#\(position)"
    }

    /// 寫進問題紀錄的說明：不同的欄位名稱，或哪一邊沒有這一筆
    var detail: String {
        switch kind {
        case .onlyInLegacy:
            MissingCode.missingInShared.rawValue

        case .onlyInShared:
            MissingCode.missingInSource.rawValue

        case .changed(let fieldNames):
            fieldNames.joined(separator: ", ")
        }
    }

    /// 訂單的照片是否不同
    var includesPhotos: Bool {
        guard entity == .order, case .changed(let fieldNames) = kind else {
            return false
        }
        return fieldNames.contains(photosFieldName)
    }
}

private extension LedgerDifference {

    /// 訂單照片在資料集的欄位名稱
    var photosFieldName: String { "photos" }
}

// MARK: - Internal Method

extension LedgerDifference {

    /// 從問題紀錄的說明取出不同的欄位名稱，哪一邊沒有這一筆只留在紀錄裡
    ///
    /// - Parameter detail: `detail` 組出的說明
    /// - Returns: 欄位名稱，只有一邊有這筆紀錄時為空字串
    static func names(in detail: String) -> String {
        MissingCode(rawValue: detail) == nil ? detail : ""
    }

    /// 找出兩邊的差異
    ///
    /// 同一個鍵可以有多筆紀錄：先消掉內容相同的，剩下的依順序配對成內容不同，多出來的算只有一邊有
    ///
    /// - Parameters:
    ///   - legacy: SwiftData 的內容
    ///   - shared: 共用資料庫的內容
    /// - Returns: 依種類再依鍵排序的差異，兩邊相同時是空的
    /// - Throws: 逐筆雜湊不同卻找不出不同的欄位時丟出 `.failed(diagnosticCode:)`
    static func find(
        legacy: Side,
        shared: Side
    ) throws(SharedLedgerError) -> [LedgerDifference] {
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

    /// 不比對訂單照片時的差異
    ///
    /// - Returns: 不含照片欄位的差異，沒有其他不同時為 `nil`
    func excludingPhotos() -> LedgerDifference? {
        guard entity == .order, case .changed(let fieldNames) = kind else {
            return self
        }
        let otherFieldNames = fieldNames.filter { $0 != photosFieldName }
        guard !otherFieldNames.isEmpty else {
            return nil
        }
        return LedgerDifference(
            entity: entity,
            key: key,
            kind: .changed(fieldNames: otherFieldNames),
            position: position
        )
    }
}

// MARK: - Private Method

private extension LedgerDifference {

    /// 一種紀錄依鍵分組，同鍵的紀錄維持原本的順序
    ///
    /// - Parameters:
    ///   - entity: 紀錄種類
    ///   - side: 比對的其中一邊
    /// - Returns: 每個鍵的紀錄
    static func entries(of entity: DatasetEntity, in side: Side) -> [Key: [Entry]] {
        let records = side.records
            .filter { $0.entity == entity }
            .map { (key: Key($0.key), sha256: $0.sha256) }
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
    static func removingEqualEntries(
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
    static func differingFieldNames(
        _ legacyRecords: [[FieldHash]],
        at legacyIndex: Int,
        _ sharedRecords: [[FieldHash]],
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
