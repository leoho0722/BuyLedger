//
//  EditorSheetClosing.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 編輯表單送出之後由誰關閉
enum EditorSheetClosing: Equatable, Sendable {

    /// 送出的當下由表單自己關閉
    case onSubmit

    /// 存檔成功後由呼叫端關閉，失敗時表單留著
    ///
    /// - Parameter isSaving: 是否正在存檔；存檔中停用送出與取消，也不能下滑關閉
    case byCaller(isSaving: Bool)
}

// MARK: - Computed Properties

extension EditorSheetClosing {

    /// 是否正在存檔
    var isSaving: Bool {
        switch self {
        case .onSubmit:
            return false

        case .byCaller(let isSaving):
            return isSaving
        }
    }
}
