//
//  ListSelection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

import SwiftUI

/// 清單的原生選取：讀出目前開啟的詳情，以及使用者選取或返回時的動作
///
/// 清單的 View 以它當欄位，在 `List(selection:)` 才組成 `Binding`：
/// 有 `Binding` 欄位的 View，每按一鍵搜尋文字會重算整份清單好幾次
struct ListSelection {

    // MARK: - Properties

    /// 讀出目前開啟詳情的識別值，沒有詳情時為 `nil`
    ///
    /// 每次都要讀目前的值：清單寫入選取之後會立刻讀回，讀到舊的值就取消選取，詳情不會打開
    let read: @MainActor () -> String?

    /// 使用者選取一列；系統返回清單時傳入 `nil`
    let write: @MainActor (_ id: String?) -> Void
}

// MARK: - Computed Properties

@MainActor
extension ListSelection {

    /// 目前開啟詳情的識別值，沒有詳情時為 `nil`
    var current: String? {
        read()
    }

    /// 交給 `List(selection:)` 的綁定
    var binding: Binding<String?> {
        Binding {
            read()
        } set: {
            write($0)
        }
    }
}
