---
name: ios-iphone-duo-simulator
description: BuyLedger 在 iPhone Duo 模擬器上實測的注意事項。在 iPhone Duo 模擬器截圖、用 ui-automation 的 screenshot／snapshot-ui／swipe 實測、切換開合姿勢 (Open／Closed) 或使用 Device Hub 的 Resize Mode 縮放視窗前 invoke，取得截圖、擷取、捲動與縮放的做法。
---

iPhone Duo 模擬器有內外兩個顯示器，姿勢分 Open 與 Closed，截圖、擷取與捲動的做法與其他模擬器不同。其他 `ui-automation` 實測的通則見 `apps/ios/CLAUDE.md` 的「`ui-automation` 實測」。

## 裝置

- **裝置類型 `iPhone Duo.simdevicetype` (`iPhone19,4`)，支援 `resizableScene`**：UDID 隨重建而變，用前一律 `mobilebuildmcp simulator list`；缺 runtime 時請使用者在 Xcode Settings › Components 下載。
- **尺寸**：Closed 為 `466×678 pt`，尺寸分類 compact／regular；Open 與 Partial 為 `951×669 pt`，regular／regular。

## 截圖與擷取

- **`ui-automation screenshot` 無法指定顯示器而失敗**，Xcode DeviceInteraction 擷取只拍外螢幕 (Open 時全黑)。
- **Open 與縮放畫面**：以 macOS `screencapture` 截 Device Hub 畫布，AX 以 `snapshot-ui` 取。
- **Closed 的版面量測**：用 Xcode 階層。

## 縮放

- **Device Hub 的 Device 選單「Enter Resize Mode」可拖曳把手連續縮放 Duo** (iPad 為灰色)，以「Exit Resize Mode」回到原姿勢。

## 捲動

- **Open 下 `ui-automation swipe` 與 Device Hub 拖曳可能捲不動清單**：改在 Closed 以 Xcode DeviceInteraction 操作後再展開 (選取跨姿勢保留)。
