package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusManager
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerInputScope
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.modifier.modifierLocalConsumer
import androidx.compose.ui.modifier.modifierLocalOf
import androidx.compose.ui.modifier.modifierLocalProvider
import androidx.compose.ui.platform.LocalFocusManager
import kotlinx.coroutines.Job
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlin.math.abs

/** 手指放開之後還要等幾個畫面更新，拖曳的距離才會全部成為內容的捲動 */
private const val RELEASE_FRAME_COUNT = 2

/** 欄位外層的 [dismissKeyboardOnScroll]；沒有套用時為 `null` */
private val ModifierLocalKeyboardDismissal = modifierLocalOf<KeyboardDismissalConnection?> { null }

/**
 * 使用者上下拖曳而且內容真的捲動時清除焦點，鍵盤也會收起；程式造成的捲動不影響
 *
 * 多行欄位捲動自己的文字時不清除，由欄位的 [reportOwnScroll] 分辨。以協助工具、滑鼠滾輪或外接鍵盤捲動時也不清除，
 * 因為和鍵盤遮住欄位時的自動捲動分不出來。[BLScreen] 與 [BLSheet] 已經套用
 *
 * @return 套用在捲動內容外層的 modifier
 */
@Composable
fun Modifier.dismissKeyboardOnScroll(): Modifier {
    val focusManager = LocalFocusManager.current
    return then(
        remember(focusManager) {
            val connection = KeyboardDismissalConnection(focusManager)
            Modifier
                .nestedScroll(connection)
                .modifierLocalProvider(ModifierLocalKeyboardDismissal) { connection }
                .pointerInput(connection) { reportDragging(connection) }
        },
    )
}

/**
 * 欄位捲動自己的文字時告訴外層的 [dismissKeyboardOnScroll]，鍵盤不會因此收起；外層沒有套用時沒有作用
 *
 * 文字捲到底之後繼續拖曳，外層的內容會跟著捲動，這時仍會收起鍵盤
 *
 * @return 套用在輸入元件的 modifier
 */
@Composable
internal fun Modifier.reportOwnScroll(): Modifier = then(
    remember {
        val connection = FieldScrollConnection()
        Modifier
            .modifierLocalConsumer { connection.dismissal = ModifierLocalKeyboardDismissal.current }
            .nestedScroll(connection)
    },
)

/**
 * 告訴 [connection] 目前的捲動是不是來自手指上下拖曳；只觀察，不影響內容收到的手勢
 *
 * 要比內容先收到觸控，內容開始捲動時才已經知道是拖曳
 *
 * 內容在收到拖曳之後才由協程捲動，很短地滑一下時，手指已經放開，所以放開之後再等 [RELEASE_FRAME_COUNT] 個畫面更新
 *
 * @receiver 捲動內容的外層
 * @param connection 要依拖曳決定是否清除焦點的物件
 */
private suspend fun PointerInputScope.reportDragging(connection: KeyboardDismissalConnection) {
    try {
        coroutineScope {
            var release: Job? = null
            awaitEachGesture {
                awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                var distance = 0f
                do {
                    val changes = awaitPointerEvent(PointerEventPass.Initial).changes
                    distance += changes.fold(0f) { sum, change -> sum + change.positionChange().y }
                    if (abs(distance) >= viewConfiguration.touchSlop) {
                        release?.cancel()
                        connection.isDragging = true
                    }
                } while (changes.any { it.pressed })
                release?.cancel()
                release = launch {
                    repeat(RELEASE_FRAME_COUNT) { withFrameNanos {} }
                    connection.isDragging = false
                }
            }
        }
    } finally {
        connection.isDragging = false
    }
}

/**
 * 內容捲動時清除焦點
 *
 * @property focusManager 內容所在視窗的焦點
 */
private class KeyboardDismissalConnection(private val focusManager: FocusManager) : NestedScrollConnection {

    /** 捲動是否來自手指上下拖曳；鍵盤遮住欄位時系統會自動捲動，來源同樣是 [NestedScrollSource.UserInput]，要用這個分辨 */
    var isDragging = false

    /** 這一次捲動裡，欄位自己的文字移動的距離；欄位比外層先收到通知 */
    var fieldDistance = 0f

    /**
     * 扣掉欄位自己移動的距離，剩下的才是外層內容的捲動
     *
     * @param consumed 裡面全部的元件移動的距離
     * @param available 沒有用到的距離
     * @param source 捲動的來源
     * @return 一直是零，不影響捲動
     */
    override fun onPostScroll(
        consumed: Offset,
        available: Offset,
        source: NestedScrollSource,
    ): Offset {
        val contentDistance = consumed.y - fieldDistance
        fieldDistance = 0f
        val isUserScroll = isDragging && source == NestedScrollSource.UserInput
        if (isUserScroll && contentDistance != 0f) focusManager.clearFocus()
        return Offset.Zero
    }
}

/** 把欄位自己移動的距離交給外層 */
private class FieldScrollConnection : NestedScrollConnection {

    /** 外層的 [dismissKeyboardOnScroll]；沒有時為 `null` */
    var dismissal: KeyboardDismissalConnection? = null

    /**
     * 記下欄位移動的距離
     *
     * @param consumed 欄位的文字移動的距離
     * @param available 沒有用到的距離，接著由外層的內容使用
     * @param source 捲動的來源
     * @return 一直是零，不影響捲動
     */
    override fun onPostScroll(
        consumed: Offset,
        available: Offset,
        source: NestedScrollSource,
    ): Offset {
        dismissal?.fieldDistance = consumed.y
        return Offset.Zero
    }
}
