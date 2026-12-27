//
//  AIModelsResponse.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

/// `GET /v1/ai-models` 的回應
struct AIModelsResponse: Decodable, Sendable {

    // MARK: - Properties

    /// 全部的供應商，依顯示的順序，包含這個版本不支援的
    let providers: [Provider]
}

// MARK: - Nested Types

extension AIModelsResponse {

    /// 一個供應商
    struct Provider: Decodable, Sendable {

        /// 供應商代碼
        let id: String

        /// 預設的模型代碼
        let defaultModel: String

        /// 可以選擇的模型，依顯示的順序
        let models: [Model]
    }

    /// 一個模型
    struct Model: Decodable, Sendable {

        /// 模型代碼
        let id: String

        /// 顯示名稱
        let name: String
    }
}
