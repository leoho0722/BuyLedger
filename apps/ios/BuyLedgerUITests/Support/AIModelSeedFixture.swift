//
//  AIModelSeedFixture.swift
//  BuyLedgerUITests
//
//  Created by Leo Ho on 2026/12/27.
//

/// UI 測試模式的 AI 模型選單，代碼與名稱對應 App 端的 `BLUITestStubs.aiModels`
struct AIModelSeedFixture {

    // MARK: - Properties

    /// Haiku 的代碼
    let haikuID = "claude-haiku-5-5"

    /// Haiku 在選單的名稱
    let haikuName = "Claude Haiku 5.5"

    /// Sonnet 的代碼，是選單的預設模型，也是從未收到選單時使用的模型
    let sonnetID = "claude-sonnet-5-6"

    /// Sonnet 在選單的名稱
    let sonnetName = "Claude Sonnet 5.6"

    /// Opus 的代碼
    let opusID = "claude-opus-5-6"

    /// Opus 在選單的名稱
    let opusName = "Claude Opus 5.6"
}
