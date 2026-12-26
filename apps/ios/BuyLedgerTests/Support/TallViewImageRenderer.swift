//
//  TallViewImageRenderer.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI
import Testing
import UIKit

/// 在主視窗分段擷取整個畫面，接成一張圖
///
/// 主視窗一次最多擷取 8192 像素高，超過時得到整張空白的圖，所以較高的畫面不能用 `drawHierarchyInKeyWindow`
@MainActor
struct TallViewImageRenderer {

    // MARK: - Private Property

    /// 每一段的高度，三倍解析度時仍低於單次擷取的上限
    private let segmentHeight: CGFloat = 2_000

    /// 畫面放在視窗外的位置，避免受安全區影響
    private let offscreenOrigin = CGPoint(x: 10_000, y: 10_000)

    // MARK: - Method

    /// 擷取整個畫面
    ///
    /// - Parameters:
    ///   - view: 要擷取的畫面，寬高由畫面自己的 `frame` 決定
    ///   - interfaceStyle: 解析動態色彩時使用的外觀
    /// - Returns: 與畫面同樣大小的圖
    /// - Throws: 找不到主視窗時的測試錯誤
    func image(of view: some View, interfaceStyle: UIUserInterfaceStyle) throws -> UIImage {
        let window = try #require(keyWindow)
        let controller = UIHostingController(rootView: view)
        controller.overrideUserInterfaceStyle = interfaceStyle
        let size = controller.sizeThatFits(in: .zero)

        let viewport = UIView(
            frame: CGRect(
                origin: offscreenOrigin,
                size: CGSize(width: size.width, height: segmentHeight)
            )
        )
        viewport.clipsToBounds = true
        let container = UIViewController()
        container.addChild(controller)
        controller.view.frame = CGRect(origin: .zero, size: size)
        viewport.addSubview(controller.view)
        container.view.addSubview(viewport)
        controller.didMove(toParent: container)

        let previousController = window.rootViewController
        window.rootViewController = container
        defer { window.rootViewController = previousController }
        container.view.layoutIfNeeded()

        let format = UIGraphicsImageRendererFormat(
            for: UITraitCollection(userInterfaceStyle: interfaceStyle)
        )
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            for top in stride(from: 0, to: size.height, by: segmentHeight) {
                controller.view.frame.origin.y = -top
                viewport.drawHierarchy(
                    in: CGRect(x: 0, y: top, width: size.width, height: segmentHeight),
                    afterScreenUpdates: true
                )
            }
        }
    }
}

// MARK: - Private Method

private extension TallViewImageRenderer {

    /// 測試 App 的主視窗
    var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
    }
}
