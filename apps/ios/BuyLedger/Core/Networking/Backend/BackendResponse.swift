//
//  BackendResponse.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

/// 後端或 API Gateway 的答覆，不論狀態碼是不是 2xx
struct BackendResponse: Sendable {

    // MARK: - Properties

    /// HTTP 狀態碼，處理答覆時先看它：API Gateway 自己回的內容沒有後端的錯誤格式
    let statusCode: Int

    /// 回應內容
    let body: Data
}

// MARK: - Computed Properties

extension BackendResponse {

    /// 後端的錯誤代碼；內容不是後端的錯誤格式時為 `nil`
    var errorCode: String? {
        let response = try? JSONDecoder().decode( // 失敗可忽略，因為不是後端的格式時只看狀態碼
            BackendErrorResponse.self,
            from: body
        )
        return response?.error.code
    }
}

// MARK: - Internal Method

extension BackendResponse {

    /// 取得 2xx 的內容
    ///
    /// - Returns: 回應內容
    /// - Throws: 狀態碼不是 2xx 時丟出 `.http(statusCode:)`
    func successBody() throws(APIError) -> Data {
        guard 200...299 ~= statusCode else {
            throw .http(statusCode: statusCode)
        }
        return body
    }

    /// 把 2xx 的內容解碼成指定的型別，不認得的欄位會略過
    ///
    /// - Parameter type: 目標解碼型別
    /// - Returns: 解碼後的值
    /// - Throws: 解碼失敗時丟出 `.decoding(underlying:)`；狀態碼不是 2xx 時和 `successBody()` 相同
    func value<Value: Decodable>(_ type: Value.Type) throws(APIError) -> Value {
        let body = try successBody()
        do {
            return try JSONDecoder().decode(type, from: body)
        } catch {
            throw .decoding(underlying: error as NSError)
        }
    }
}
