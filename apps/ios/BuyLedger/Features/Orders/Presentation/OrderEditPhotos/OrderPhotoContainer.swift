//
//  OrderPhotoContainer.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI

/// 載入一張訂單照片，內容由呼叫端依載入階段決定
struct OrderPhotoContainer<Content: View>: View {

    // MARK: - Properties

    /// 照片的載入階段；內容不進共用的畫面狀態，由顯示它的畫面自己持有
    @State private var phase: OrderPhotoPhase = .loading

    /// 要顯示的照片
    let reference: OrderPhotoReference

    /// 讀取並核對照片
    let loader: OrderPhotoLoader

    /// 依載入階段建立畫面內容
    @ViewBuilder let content: (_ phase: OrderPhotoPhase) -> Content

    // MARK: - Body

    /// 目前階段的內容，換成另一張照片時重新載入；用 `ZStack` 包住，階段切換時才不會重新讀取
    var body: some View {
        ZStack {
            content(phase)
        }
        .task(id: reference) {
            await load()
        }
    }
}

// MARK: - Private Method

private extension OrderPhotoContainer {

    /// 讀取照片並更新階段；畫面消失後不更新，再次出現時重新讀取
    func load() async {
        let newPhase: OrderPhotoPhase
        do throws(PhotoLoadError) {
            newPhase = .loaded(try await loader.load(reference))
        } catch {
            newPhase = .failed
        }
        guard !Task.isCancelled else {
            return
        }
        phase = newPhase
    }
}

// MARK: - Preview

#if DEBUG

#Preview("載入失敗") {
    OrderPhotoContainer(
        reference: OrderPhotoReference(savedPhotoHash: "sample"),
        loader: OrderPhotoLoader(photosByHash: [:])
    ) { phase in
        Text(verbatim: String(describing: phase))
    }
}

#endif
