//
//  BackendContractSampleReader.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import Foundation

/// 讀取 App 與後端共用的回應樣本 (`shared/backend-contract`)
struct BackendContractSampleReader {

    // MARK: - Properties

    /// 放樣本的目錄
    private let directory = TestPaths().backendContract
}

// MARK: - Internal Method

extension BackendContractSampleReader {

    /// 讀取一份樣本
    ///
    /// - Parameter name: 樣本的檔名，未來版以 `future/` 開頭
    /// - Returns: 樣本的內容
    /// - Throws: 讀不到檔案時丟出錯誤
    func read(_ name: String) throws -> Data {
        try Data(contentsOf: directory.appending(path: name))
    }

    /// 讀取加密憑證的樣本
    ///
    /// - Returns: 樣本的內容
    /// - Throws: 讀不到檔案或內容不符時丟出錯誤
    func readSealedCredential() throws -> SealedCredentialSample {
        try JSONDecoder().decode(SealedCredentialSample.self, from: read("sealed-key.json"))
    }
}
