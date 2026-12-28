package com.leoho.buyledger.ui.navigation

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.State
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.ViewModel
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.repeatOnLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.leoho.buyledger.shared.presentation.Store

/**
 * 持有一個畫面的共用 Store：旋轉後沿用同一個，畫面從返回堆疊移除時關閉
 *
 * 畫面還有壽命和 Store 相同的平台物件時，建立它的子類別
 *
 * @param S 狀態的型別
 * @param I 意圖的型別
 * @param O 輸出的型別
 * @property store 畫面使用的 Store
 * @param handleOutput 處理輸出的函式；壽命比畫面長，只能使用 Coordinator，不可以使用畫面裡的物件
 */
open class StoreViewModel<S : Any, I : Any, O : Any>(
    val store: Store<S, I, O>,
    handleOutput: (O) -> Unit,
) : ViewModel() {

    /** 收取輸出與關閉的規則 */
    private val handle = StoreHandle(store, handleOutput)

    /** 取走等待中的輸出並依序處理；畫面在前景收到通知時呼叫 */
    fun deliverOutputs() {
        handle.deliverOutputs()
    }

    /** 每次有新的輸出時取走並處理；直到取消才返回 */
    suspend fun collectOutputs() {
        handle.collectOutputs()
    }

    /** 畫面已經離開：關閉 Store，再處理還沒取走的輸出 */
    override fun onCleared() {
        handle.close()
    }
}

/**
 * 取得目前這一層的 [StoreViewModel]，第一次時建立 Store；一層只能有一個
 *
 * @param S 狀態的型別
 * @param I 意圖的型別
 * @param O 輸出的型別
 * @param makeStore 建立 Store
 * @param handleOutput 處理輸出的函式，只使用第一次傳入的
 * @return 這一層的 [StoreViewModel]，旋轉後是同一個
 */
@Composable
fun <S : Any, I : Any, O : Any> storeViewModel(
    makeStore: () -> Store<S, I, O>,
    handleOutput: (O) -> Unit,
): StoreViewModel<S, I, O> = viewModel { StoreViewModel(makeStore(), handleOutput) }

/**
 * 收集狀態，並在畫面可見時處理輸出；畫面在背景時送出的輸出，回到前景後才處理
 *
 * @receiver 這個畫面的 [StoreViewModel]
 * @return 目前的狀態
 */
@Composable
fun <S : Any, I : Any, O : Any> StoreViewModel<S, I, O>.collectScreenState(): State<S> {
    val lifecycleOwner = LocalLifecycleOwner.current
    LaunchedEffect(this, lifecycleOwner) {
        lifecycleOwner.repeatOnLifecycle(Lifecycle.State.STARTED) { collectOutputs() }
    }
    return store.state.collectAsStateWithLifecycle()
}
