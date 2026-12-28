@file:OptIn(ExperimentalMaterial3Api::class)

package com.leoho.buyledger.ui.navigation

import androidx.annotation.StringRes
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.SheetState
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.ProvidableCompositionLocal
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.window.Dialog
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.rememberLifecycleOwner
import androidx.navigation3.runtime.NavEntry
import androidx.navigation3.runtime.get
import androidx.navigation3.scene.OverlayScene
import androidx.navigation3.scene.Scene
import androidx.navigation3.scene.SceneStrategy
import androidx.navigation3.scene.SceneStrategyScope
import io.github.leoho0722.leokit.components.LKSheet

/**
 * 最上層是 sheet 或對話框時，在自己的視窗顯示它，下層的畫面留在後面
 *
 * 關閉時移除那一層，而不是最上層：關閉的動畫期間再按一次返回時，會收到第二次關閉的通知
 *
 * Navigation 3 的 `DialogSceneStrategy` 只能移除最上層，所以對話框也由這裡顯示
 *
 * @param T 返回堆疊一層的型別
 * @property removeEntry 從返回堆疊移除一層；已經移除時不做事
 */
internal class OverlaySceneStrategy<T : Any>(private val removeEntry: (EntryLocation) -> Unit) : SceneStrategy<T> {

    /**
     * 決定目前的返回堆疊要不要以 sheet 或對話框顯示
     *
     * @param entries 由下而上的每一層
     * @return 最上層的 sheet 或對話框；最上層是一般畫面或表單時為 `null`
     */
    override fun SceneStrategyScope<T>.calculateScene(entries: List<NavEntry<T>>): Scene<T>? {
        val entry = entries.lastOrNull() ?: return null
        val location = entry.metadata[EntryLocationKey] ?: return null
        val overlaidEntries = entries.dropLast(1)
        val onClose = { removeEntry(location) }
        return when (val presentation = entry.metadata[PresentationKey]) {
            is ScreenPresentation.Sheet -> SheetScene(entry, overlaidEntries, presentation.titleId, onClose)
            ScreenPresentation.Dialog -> DialogScene(entry, overlaidEntries, onClose)
            ScreenPresentation.Screen, ScreenPresentation.Form, null -> null
        }
    }
}

/** 目前所在的 sheet 或對話框怎麼關閉；不在它們裡面時為 `null`，由 [OnDismissRequest] 使用 */
internal val LocalOverlayDismissal: ProvidableCompositionLocal<OverlayDismissal?> = staticCompositionLocalOf { null }

/** 一個 sheet 或對話框的關閉方式，由裡面的畫面用 [OnDismissRequest] 決定 */
internal class OverlayDismissal {

    /** 畫面怎麼處理使用者的關閉要求；沒有指定時移除這一層 */
    var onRequest: (() -> Unit)? = null

    /** 顯示中的 sheet；還沒顯示或是對話框時為 `null` */
    var sheetState: SheetState? = null

    /** 播完收起的動畫才返回 */
    suspend fun hide() {
        sheetState?.hide()
    }
}

/**
 * 在自己的視窗顯示最上層
 *
 * @param T 返回堆疊一層的型別
 * @property entry 最上層
 * @property overlaidEntries 留在後面的每一層
 * @property onClose 移除這一層；可能呼叫很多次
 */
private abstract class OverlayEntryScene<T : Any>(
    protected val entry: NavEntry<T>,
    final override val overlaidEntries: List<NavEntry<T>>,
    private val onClose: () -> Unit,
) : OverlayScene<T> {

    /** 顯示中的關閉方式；還沒顯示時為 `null` */
    protected var dismissal: OverlayDismissal? = null
        private set

    /** 辨識這個視窗，和它的內容相同 */
    final override val key: Any = entry.contentKey

    /** 只顯示最上層 */
    final override val entries: List<NavEntry<T>> = listOf(entry)

    /** 關閉之後剩下的每一層 */
    final override val previousEntries: List<NavEntry<T>> = overlaidEntries

    /** 顯示在自己的視窗裡的內容 */
    final override val content: @Composable () -> Unit = {
        val currentDismissal = remember { OverlayDismissal() }
        SideEffect { dismissal = currentDismissal }
        // 新的視窗會換掉生命週期，要改回這一層自己的，關閉之後才不會再收到輸出
        val lifecycleOwner = rememberLifecycleOwner()
        OverlayWindow(
            dismissal = currentDismissal,
            onDismissRequest = { (currentDismissal.onRequest ?: onClose)() },
        ) {
            CompositionLocalProvider(
                LocalLifecycleOwner provides lifecycleOwner,
                LocalOverlayDismissal provides currentDismissal,
            ) { entry.Content() }
        }
    }

    /**
     * 顯示內容的視窗
     *
     * @param dismissal 這個視窗的關閉方式
     * @param onDismissRequest 使用者以返回手勢、下滑或點擊外側關閉
     * @param content 視窗的內容
     */
    @Composable
    protected abstract fun OverlayWindow(
        dismissal: OverlayDismissal,
        onDismissRequest: () -> Unit,
        content: @Composable () -> Unit,
    )

    /**
     * 比較顯示的內容；顯示的方式與標題包含在 [entry] 裡
     *
     * @param other 另一個物件
     * @return 顯示的內容相同時為 `true`
     */
    final override fun equals(other: Any?): Boolean =
        other is OverlayEntryScene<*> && entry == other.entry && overlaidEntries == other.overlaidEntries

    /**
     * 和 [equals] 比較相同的內容
     *
     * @return 雜湊值
     */
    final override fun hashCode(): Int = 31 * entry.hashCode() + overlaidEntries.hashCode()
}

/**
 * 以 LeoKit 的 sheet 顯示最上層
 *
 * @param T 返回堆疊一層的型別
 * @param entry sheet 的內容
 * @param overlaidEntries 留在後面的每一層
 * @property titleId 標題的字串資源
 * @param onClose 移除這一層；可能呼叫很多次
 */
private class SheetScene<T : Any>(
    entry: NavEntry<T>,
    overlaidEntries: List<NavEntry<T>>,
    @param:StringRes private val titleId: Int,
    onClose: () -> Unit,
) : OverlayEntryScene<T>(entry, overlaidEntries, onClose) {

    /**
     * 從底部出現的 sheet
     *
     * @param dismissal 這個 sheet 的關閉方式
     * @param onDismissRequest 使用者以返回手勢、下滑或點擊外側關閉
     * @param content sheet 的內容
     */
    @Composable
    override fun OverlayWindow(
        dismissal: OverlayDismissal,
        onDismissRequest: () -> Unit,
        content: @Composable () -> Unit,
    ) {
        val state = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        SideEffect { dismissal.sheetState = state }
        LKSheet(title = stringResource(titleId), onDismissRequest = onDismissRequest, sheetState = state) { content() }
    }

    /** 從返回堆疊移除之後，先播完收起的動畫再消失 */
    override suspend fun onRemove() {
        dismissal?.hide()
    }
}

/**
 * 以對話框顯示最上層，背景由內容自己畫出
 *
 * @param T 返回堆疊一層的型別
 * @param entry 對話框的內容
 * @param overlaidEntries 留在後面的每一層
 * @param onClose 移除這一層；可能呼叫很多次
 */
private class DialogScene<T : Any>(
    entry: NavEntry<T>,
    overlaidEntries: List<NavEntry<T>>,
    onClose: () -> Unit,
) : OverlayEntryScene<T>(entry, overlaidEntries, onClose) {

    /**
     * 對話框
     *
     * @param dismissal 不使用，對話框不會自己收起
     * @param onDismissRequest 使用者以返回手勢或點擊外側關閉
     * @param content 對話框的內容
     */
    @Composable
    override fun OverlayWindow(
        dismissal: OverlayDismissal,
        onDismissRequest: () -> Unit,
        content: @Composable () -> Unit,
    ) {
        Dialog(onDismissRequest = onDismissRequest, content = content)
    }
}
