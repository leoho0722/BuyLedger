//
//  RootWindowView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import LeoKit
import SwiftUI

/// 一個視窗的最外層：第一次出現時建立這個視窗的 Coordinator，之後 SwiftUI 重建時都沿用它
struct RootWindowView: View {

    // MARK: - Properties

    /// 這個視窗的根 Coordinator，和視窗一樣長壽；第一次出現之前為 `nil`
    @State private var coordinator: AppCoordinator?

    /// 由 App 進入點建立、所有視窗共用的物件
    let dependencies: AppCoordinator.Dependencies

    // MARK: - Body

    /// `onAppear` 在第一個畫面顯示之前執行完，所以不會看到建立之前的背景；背景和啟動階段還在判斷時相同
    var body: some View {
        ZStack {
            if let coordinator {
                RootView(coordinator: coordinator)
            } else {
                LKColor.bgCanvas
                    .ignoresSafeArea()
            }
        }
        .onAppear {
            guard coordinator == nil else {
                return
            }
            coordinator = AppCoordinator(dependencies: dependencies)
        }
    }
}
