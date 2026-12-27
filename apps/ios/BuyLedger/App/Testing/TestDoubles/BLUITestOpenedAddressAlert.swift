//
//  BLUITestOpenedAddressAlert.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/27.
//

#if DEBUG

import UIKit

/// 不開啟瀏覽器，改在提示框的標題顯示要開啟的網址，讓 UI 測試比對
enum BLUITestOpenedAddressAlert { }

// MARK: - Internal Method

extension BLUITestOpenedAddressAlert {

    /// 在目前的視窗顯示要開啟的網址
    ///
    /// - Parameter address: 要開啟的網址
    @MainActor
    static func show(_ address: URL) {
        let windowScenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let alert = UIAlertController(
            title: address.absoluteString,
            message: nil,
            preferredStyle: .alert
        )
        windowScenes.compactMap(\.keyWindow).first?.rootViewController?.present(
            alert,
            animated: false
        )
    }
}

#endif
