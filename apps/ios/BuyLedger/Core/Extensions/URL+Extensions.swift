//
//  URL+Extensions.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation

// MARK: - Internal Method

extension URL {

    /// 等檔案或目錄的內容寫進儲存裝置才返回，之後斷電也不會遺失
    ///
    /// - Throws: 打不開檔案或寫入失敗時丟出 `POSIXError`
    /// - Note: Apple 平台的 `fsync` 只送到裝置的快取，所以使用 `F_FULLFSYNC`
    /// - Note: 不可用在開啟中的 SQLite 資料庫檔案：關閉描述元時，同一個行程的 SQLite 會失去檔案鎖
    func synchronizeToStorage() throws(POSIXError) {
        let descriptor = open(path(percentEncoded: false), O_RDONLY)
        guard descriptor >= 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        defer { close(descriptor) }

        guard fcntl(descriptor, F_FULLFSYNC) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }
}
