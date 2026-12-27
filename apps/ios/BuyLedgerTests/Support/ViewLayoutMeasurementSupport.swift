//
//  ViewLayoutMeasurementSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/27.
//

import SwiftUI
import Testing
import UIKit

/// 跨測試套件共用的真實渲染與安全區測量輔助器
@MainActor
enum ViewLayoutMeasurementSupport {

    // MARK: - Properties

    /// 根層具名座標空間名稱
    static let coordinateSpaceName = "ViewLayoutMeasurementRootSpace"
}

// MARK: - Nested Types

@MainActor
extension ViewLayoutMeasurementSupport {

    /// 視圖佈局與安全區測量結果快照
    struct Snapshot: Equatable, Sendable {

        /// UIKit hosting view 之 `bounds` 實測值
        let hostBounds: CGRect

        /// UIKit hosting view 之有效 `safeAreaInsets` 實測值
        let uiKitSafeAreaInsets: UIEdgeInsets

        /// UIKit hosting view 在全域 (window/screen) 座標系下之原點實測值
        let hostGlobalOrigin: CGPoint

        /// SwiftUI 根層 `GeometryProxy.size` 實測值
        let rootSize: CGSize

        /// SwiftUI 根層 `GeometryProxy.safeAreaInsets` 實測值
        let rootSafeAreaInsets: EdgeInsets

        /// SwiftUI 根層座標空間原點相對於 `global` 之位置實測值
        let rootGlobalOrigin: CGPoint

        /// 前景 anchor 之內部內容 `frame` (相對於根具名座標空間) 實測值 (raw `frame`)
        let innerContentFrame: CGRect

        /// UIKit 官方有效安全區域矩形 (`hostBounds.inset(by: uiKitSafeAreaInsets)`)
        var uiKitSafeRect: CGRect {
            hostBounds.inset(by: uiKitSafeAreaInsets)
        }

        /// SwiftUI 根層相對於 UIKit hosting view 之原點位移實測值
        var rootOriginInHost: CGPoint {
            CGPoint(
                x: rootGlobalOrigin.x - hostGlobalOrigin.x,
                y: rootGlobalOrigin.y - hostGlobalOrigin.y
            )
        }

        /// 前景 anchor 轉換至 UIKit host 視圖座標系下之 `frame` 實測值
        var innerContentFrameInHost: CGRect {
            CGRect(
                x: innerContentFrame.origin.x + rootOriginInHost.x,
                y: innerContentFrame.origin.y + rootOriginInHost.y,
                width: innerContentFrame.width,
                height: innerContentFrame.height
            )
        }

        /// 完整的佈局與座標診斷字串，測試失敗時印出以便比對
        var diagnosticDescription: String {
            """
            [ViewLayoutMeasurementSupport.Snapshot Diagnostic]
            - hostBounds: \(hostBounds)
            - hostGlobalOrigin: \(hostGlobalOrigin)
            - uiKitSafeAreaInsets: (top: \(uiKitSafeAreaInsets.top), left: \(uiKitSafeAreaInsets.left), bottom: \(uiKitSafeAreaInsets.bottom), right: \(uiKitSafeAreaInsets.right))
            - uiKitSafeRect: \(uiKitSafeRect)
            - rootSize: \(rootSize)
            - rootSafeAreaInsets: (top: \(rootSafeAreaInsets.top), leading: \(rootSafeAreaInsets.leading), bottom: \(rootSafeAreaInsets.bottom), trailing: \(rootSafeAreaInsets.trailing))
            - rootGlobalOrigin: \(rootGlobalOrigin)
            - rootOriginInHost: \(rootOriginInHost)
            - innerContentFrame (raw): \(innerContentFrame)
            - innerContentFrameInHost: \(innerContentFrameInHost)
            """
        }
    }

    /// 根層幾何與內部前景 anchor 的單次測量樣本
    private struct Sample: Equatable, Sendable {

        /// 根層幾何之實測尺寸
        let rootSize: CGSize

        /// 根層幾何之實測安全區邊距
        let rootSafeAreaInsets: EdgeInsets

        /// 根層幾何在全域座標空間之原點位置
        let rootGlobalOrigin: CGPoint

        /// 前景 anchor 在根具名座標空間中之相應 `frame`
        let innerContentFrame: CGRect
    }

    /// 前景內容之 `frame` 傳遞 `PreferenceKey`
    struct InnerFramePreferenceKey: PreferenceKey {

        /// 預設 `frame` 值，未觸發前為 `nil`
        static let defaultValue: CGRect? = nil

        /// 合併 preference 值，取最新有效 `frame`
        ///
        /// - Parameters:
        ///   - value: 當前累積之 `frame`
        ///   - nextValue: 下一閉包提供之 `frame`
        static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
            value = nextValue() ?? value
        }
    }

    /// 追蹤與記錄佈局樣本之主執行緒記錄器，具備修訂版本號與安靜區間收斂檢查能力
    @MainActor
    private final class SampleRecorder {

        /// 最新測量到的佈局樣本
        private(set) var latestSample: Sample?

        /// 樣本修訂版本號 (每次新樣本湧入時遞增)
        private(set) var revision: Int = 0

        /// 記錄新的佈局樣本並遞增修訂版本號
        ///
        /// - Parameter sample: 最新測量樣本
        func record(_ sample: Sample) {
            latestSample = sample
            revision &+= 1
        }

        /// 等待幾何更新收斂至穩定狀態
        ///
        /// 主執行緒停住後恢復時，還沒執行的排版要先做完，所以分成多次短的檢查，不只等一次
        ///
        /// - Returns: 連續 5 次檢查都沒有新樣本時的樣本；沒有樣本，或檢查 1,000 次仍未收斂時為 `nil`
        /// - Throws: 等待過程中任務被取消時丟出 `CancellationError`
        func waitForStable() async throws -> Sample? {
            guard try await BoundedPolling.wait(until: { latestSample != nil }) else {
                return nil
            }

            var observedRevision = revision
            var quietCheckCount = 0
            for _ in 0..<1_000 {
                try await ContinuousClock().sleep(for: .milliseconds(10))
                quietCheckCount = revision == observedRevision ? quietCheckCount + 1 : 0
                observedRevision = revision
                if quietCheckCount == 5 {
                    return latestSample
                }
            }
            return nil
        }
    }

    /// 用於探測 SwiftUI 根層 `GeometryProxy` 與內部 Anchor 的宿主探針視圖
    private struct Probe<Content: View>: View {

        /// 注入環境之 Dynamic Type 字級
        let dynamicTypeSize: DynamicTypeSize

        /// 採樣完成時於主執行緒派送樣本之回呼閉包
        let onSample: @MainActor (Sample) -> Void

        /// 建構內部受測內容之閉包
        @ViewBuilder let makeContent: () -> Content

        /// 探針畫面：根層 `GeometryReader` 提供測量空間，內部 anchor 樣本送至 `MainActor` recorder
        var body: some View {
            GeometryReader { rootProxy in
                makeContent()
                    .onPreferenceChange(InnerFramePreferenceKey.self) {
                        reportSample(rootProxy: rootProxy, innerFrame: $0)
                    }
            }
            .coordinateSpace(name: ViewLayoutMeasurementSupport.coordinateSpaceName)
            .environment(\.dynamicTypeSize, dynamicTypeSize)
        }

        /// 把內部 anchor 的 `frame` 與根層幾何組成樣本，並於主執行緒送出
        ///
        /// - Parameters:
        ///   - rootProxy: 根層 `GeometryReader` 提供的幾何代理
        ///   - innerFrame: 內部 anchor 的 `frame`，尚未觸發時為 `nil`
        private func reportSample(rootProxy: GeometryProxy, innerFrame: CGRect?) {
            guard let innerFrame else {
                return
            }
            let sample = Sample(
                rootSize: rootProxy.size,
                rootSafeAreaInsets: rootProxy.safeAreaInsets,
                rootGlobalOrigin: rootProxy.frame(in: .global).origin,
                innerContentFrame: innerFrame
            )
            Task { @MainActor in
                onSample(sample)
            }
        }
    }
}

// MARK: - Internal Method

@MainActor
extension ViewLayoutMeasurementSupport {

    /// 在真實 `UIWindowScene` 宿主中測量視圖之佈局快照
    ///
    /// - Parameters:
    ///   - containerSize: 視窗與宿主控制器之容器尺寸
    ///   - additionalSafeAreaInsets: 注入宿主控制器之額外安全區邊距，裝置左右的系統安全區會先抵銷
    ///   - dynamicTypeSize: 注入環境之 Dynamic Type 字級
    ///   - makeView: 視圖建構閉包
    /// - Returns: 測量完成之 `Snapshot` 快照，逾時未取得時為 `nil`
    /// - Throws: 無連線視窗場景時 `#require` 丟出錯誤；等待期間被取消時丟出 `CancellationError`
    static func measureLayout<Content: View>(
        containerSize: CGSize,
        additionalSafeAreaInsets: UIEdgeInsets = .zero,
        dynamicTypeSize: DynamicTypeSize = .large,
        @ViewBuilder makeView: @escaping () -> Content
    ) async throws -> Snapshot? {
        let windowScene = try #require(
            try await Self.waitForConnectedWindowScene(),
            "等待 20 次後仍無已連線的 UIWindowScene"
        )
        let recorder = SampleRecorder()
        let probe = Probe(
            dynamicTypeSize: dynamicTypeSize,
            onSample: { recorder.record($0) },
            makeContent: makeView
        )
        let hostingController = UIHostingController(rootView: probe)
        hostingController.view.frame = CGRect(origin: .zero, size: containerSize)

        let window = UIWindow(windowScene: windowScene)
        window.frame = CGRect(origin: .zero, size: containerSize)
        // 視窗有畫面才回報裝置安全區，用空畫面讀取才不會留下受測畫面的舊樣本
        window.rootViewController = UIViewController()
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }

        window.isHidden = false
        window.layoutIfNeeded()
        // 抵銷裝置左右的系統安全區 (如 Duo)，讓同樣的容器尺寸在各裝置量到相同結果
        let deviceInsets = window.safeAreaInsets
        hostingController.additionalSafeAreaInsets = UIEdgeInsets(
            top: additionalSafeAreaInsets.top,
            left: additionalSafeAreaInsets.left - deviceInsets.left,
            bottom: additionalSafeAreaInsets.bottom,
            right: additionalSafeAreaInsets.right - deviceInsets.right
        )
        window.rootViewController = hostingController
        hostingController.updateTraitsIfNeeded()
        hostingController.view.updateTraitsIfNeeded()
        hostingController.view.setNeedsLayout()
        hostingController.view.layoutIfNeeded()
        window.layoutIfNeeded()

        // 排版可能分多輪完成，等幾何在安靜區間內不再變動才採用，避免讀到排版中途的數值
        let stableSample = try await recorder.waitForStable()

        guard let sample = stableSample else {
            return nil
        }

        let hostGlobalOrigin = hostingController.view.convert(CGPoint.zero, to: nil)

        return Snapshot(
            hostBounds: hostingController.view.bounds,
            uiKitSafeAreaInsets: hostingController.view.safeAreaInsets,
            hostGlobalOrigin: hostGlobalOrigin,
            rootSize: sample.rootSize,
            rootSafeAreaInsets: sample.rootSafeAreaInsets,
            rootGlobalOrigin: sample.rootGlobalOrigin,
            innerContentFrame: sample.innerContentFrame
        )
    }

    /// 在真實 `UIWindowScene` 上顯示視圖，讓 `.task` 等生命週期照實執行
    ///
    /// - Parameter view: 要顯示的視圖
    /// - Returns: 顯示中的視窗，呼叫端結束時要隱藏它並清掉 `rootViewController`
    /// - Throws: 無連線視窗場景時 `#require` 丟出錯誤；等待期間被取消時丟出 `CancellationError`
    static func show<Content: View>(_ view: Content) async throws -> UIWindow {
        let windowScene = try #require(
            try await Self.waitForConnectedWindowScene(),
            "等待 20 次後仍無已連線的 UIWindowScene"
        )
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UIHostingController(rootView: view)
        window.isHidden = false
        window.layoutIfNeeded()
        return window
    }

    /// 找出視窗裡的導覽控制器
    ///
    /// - Parameter window: 顯示中的視窗
    /// - Returns: 最先找到的導覽控制器；畫面沒有導覽堆疊時為 `nil`
    static func navigationController(in window: UIWindow) -> UINavigationController? {
        var pending = [window.rootViewController].compactMap { $0 }
        while let controller = pending.popLast() {
            if let navigation = controller as? UINavigationController {
                return navigation
            }
            pending.append(contentsOf: controller.children)
        }
        return nil
    }
}

// MARK: - Private Method

@MainActor
private extension ViewLayoutMeasurementSupport {

    /// 在主執行緒有限次等待已連線的 `UIWindowScene`
    ///
    /// - Returns: 最多等待 20 次取得的視窗場景，仍未連線時為 `nil`
    /// - Throws: 等待期間被取消時丟出 `CancellationError`
    static func waitForConnectedWindowScene() async throws -> UIWindowScene? {
        for _ in 0..<20 {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            if let scene = scenes.first {
                return scene
            }
            try await ContinuousClock().sleep(for: .milliseconds(100))
        }
        return nil
    }
}
