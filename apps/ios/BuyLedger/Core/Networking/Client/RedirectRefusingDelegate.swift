//
//  RedirectRefusingDelegate.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/27.
//

import Foundation

/// 不跟隨轉址，把轉址的回應原樣交回
///
/// `URLSession` 預設會帶著自訂標頭與內容送往轉址的主機，憑證與摘要內容會因此外流
final class RedirectRefusingDelegate: NSObject {

}

// MARK: - URLSessionTaskDelegate

extension RedirectRefusingDelegate: URLSessionTaskDelegate {

    /// 拒絕每一次轉址，由要求轉址的回應結束這次請求
    ///
    /// - Parameters:
    ///   - session: 送出請求的 `URLSession`
    ///   - task: 收到轉址的工作
    ///   - response: 要求轉址的回應
    ///   - request: 系統準備送往新位置的請求
    ///   - completionHandler: 固定傳入 `nil`
    /// - Note: 不可改成 `async` 的版本，Swift 6.4.4 編譯它時會當掉
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}
