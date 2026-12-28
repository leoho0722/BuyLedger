package com.leoho.buyledger.ui.designsystem

import androidx.compose.runtime.Composable
import androidx.compose.runtime.saveable.SaveableStateHolder

/** 一個視窗只有一份內容 */
private const val WINDOW_CONTENT_KEY = "window"

/**
 * sheet 或對話框的內容，捲動位置與頁碼跟著開啟它的畫面保存
 *
 * 視窗有自己的保存狀態，鎖定 App 時會和視窗一起消失。[SaveableStateHolder] 要在視窗外以
 * `rememberSaveableStateHolder` 建立，解鎖後才會回到原本的位置；關閉之後再開啟時從頭開始
 *
 * 在畫面不顯示的期間關閉時，保存的位置會留給下一次：沒有開啟視窗時仍在組成中的元件要呼叫 [clearWindowContent]，
 * 由呼叫端決定要不要組成的對話框與選擇器無法得知，仍會停在上次的位置
 *
 * @receiver 在視窗外建立的保存狀態
 * @param content 視窗的內容
 */
@Composable
internal fun SaveableStateHolder.WindowContent(content: @Composable () -> Unit) {
    SaveableStateProvider(WINDOW_CONTENT_KEY, content)
}

/**
 * 移除 [WindowContent] 保存的捲動位置與頁碼，沒有開啟視窗時呼叫
 *
 * @receiver 在視窗外建立的保存狀態
 */
internal fun SaveableStateHolder.clearWindowContent() {
    removeState(WINDOW_CONTENT_KEY)
}
