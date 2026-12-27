//
//  AISummaryCredential.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/27.
//

/// 送給 AI 供應商的憑證，種類決定放進哪一個請求標頭；印出時只有種類，沒有內容
enum AISummaryCredential: Equatable, Sendable {

    /// 短效 token，放進 `Authorization: Bearer`
    ///
    /// - Parameter token: token 的內容
    case accessToken(String)

    /// API Key，放進供應商的 API Key 標頭
    ///
    /// - Parameter key: Key 的內容
    case apiKey(String)
}

// MARK: - CustomDebugStringConvertible

extension AISummaryCredential: CustomDebugStringConvertible {

    /// 和 `description` 相同
    var debugDescription: String {
        description
    }
}

// MARK: - CustomReflectable

extension AISummaryCredential: CustomReflectable {

    /// 沒有子項，`dump(_:)` 與測試的失敗訊息才不會印出內容
    var customMirror: Mirror {
        Mirror(self, children: [], displayStyle: .enum)
    }
}

// MARK: - CustomStringConvertible

extension AISummaryCredential: CustomStringConvertible {

    /// 種類的名稱與固定的遮蔽字串
    var description: String {
        switch self {
        case .accessToken:
            "accessToken(***)"

        case .apiKey:
            "apiKey(***)"
        }
    }
}
