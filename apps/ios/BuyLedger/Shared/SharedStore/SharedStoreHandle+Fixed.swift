//
//  SharedStoreHandle+Fixed.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import Foundation

#if DEBUG

// MARK: - Init

extension SharedStoreHandle {

    /// 建立內容固定的 handle，送出意圖與取走輸出都沒有作用，供 Preview 與畫面快照使用
    ///
    /// - Parameter viewState: 固定顯示的值
    convenience init(fixed viewState: ViewState) {
        // 宿主以物件辨認狀態有沒有改變，固定回傳同一個物件就不會重新對映
        let state = NSObject()
        self.init(
            source: SharedStoreSource(
                currentState: { state },
                makeViewState: { _ in viewState },
                send: { _ in },
                takeOutputs: { [] },
                observeState: { _ in },
                observeOutputs: { _ in },
                close: {}
            )
        )
    }
}

#endif
