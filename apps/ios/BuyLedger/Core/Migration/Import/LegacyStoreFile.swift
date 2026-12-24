//
//  LegacyStoreFile.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation

/// SwiftData 的資料庫檔案，以及匯入前要對它做的檢查與備份
struct LegacyStoreFile: Sendable {

    // MARK: - Properties

    /// 資料庫檔案的位置
    let url: URL

    /// 這個檔案的冷備份
    let backup: MigrationColdBackup

    /// 讀取指定位置可以用來保存重要資料的空間，讀不到時為 `nil`
    let readAvailableCapacity: @Sendable (URL) -> Int64?
}

// MARK: - Computed Properties

extension LegacyStoreFile {

    /// 資料庫檔案的位元組數，包含還在 `-wal` 的內容；一份冷備份最多這麼大
    var byteCount: Int64 {
        let writeAheadLogURL = url.deletingLastPathComponent()
            .appending(path: url.lastPathComponent + "-wal")
        return [url, writeAheadLogURL].reduce(0) { $0 + size(of: $1) }
    }

    /// 空間是否夠放一份冷備份與一份照片檔；照片存在資料庫檔案裡，所以各以整個檔案計算
    var hasSufficientSpaceForImport: Bool {
        hasSpace(for: byteCount * 2)
    }
}

// MARK: - Internal Method

extension LegacyStoreFile {

    /// 判斷資料庫所在的位置放不放得下指定的大小
    ///
    /// - Parameter requiredByteCount: 需要的位元組數
    /// - Returns: 放得下時為 `true`，讀不到剩餘空間時當成放不下
    func hasSpace(for requiredByteCount: Int64) -> Bool {
        guard let availableCapacity = readAvailableCapacity(url.deletingLastPathComponent()) else {
            return false
        }
        return availableCapacity >= requiredByteCount
    }
}

// MARK: - Private Method

private extension LegacyStoreFile {

    /// 讀取檔案大小
    ///
    /// - Parameter file: 檔案的位置
    /// - Returns: 位元組數，檔案不存在時為 0
    func size(of file: URL) -> Int64 {
        let values = try? file.resourceValues(forKeys: [.fileSizeKey])  // 失敗代表沒有這個檔案
        return Int64(values?.fileSize ?? 0)
    }
}
