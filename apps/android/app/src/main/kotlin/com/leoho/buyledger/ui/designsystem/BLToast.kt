package com.leoho.buyledger.ui.designsystem

import androidx.compose.material3.SnackbarHostState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.ui.Modifier
import io.github.leoho0722.leokit.components.LKToastHost

/** 畫面底部短暫顯示的訊息；傳給 [BLScreen] 才會顯示 */
@Stable
class BLToastState {

    /** 依序顯示訊息的佇列 */
    internal val hostState = SnackbarHostState()

    /**
     * 顯示一則訊息，直到訊息消失才返回；取消時訊息立刻消失
     *
     * @param message 要顯示的文字，出現時由 TalkBack 朗讀
     */
    suspend fun show(message: String) {
        hostState.showSnackbar(message)
    }
}

/**
 * 顯示訊息的位置
 *
 * @param state 要顯示的訊息
 * @param modifier 外部傳入的 modifier
 */
@Composable
internal fun BLToastHost(state: BLToastState, modifier: Modifier = Modifier) {
    LKToastHost(state.hostState, modifier)
}
