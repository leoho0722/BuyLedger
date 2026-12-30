@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.TemporaryLedger
import com.leoho.buyledger.shared.data.fileDriverFactory
import com.leoho.buyledger.shared.data.valueOrFail
import com.leoho.buyledger.shared.data.writeFile
import kotlinx.coroutines.CoroutineDispatcher
import kotlin.time.Clock

/**
 * 對照測試使用的暫存帳本：寫入資料集與照片，用完關閉並刪除
 *
 * @property clock 資料庫連線使用的時鐘
 * @property dispatcher 執行資料庫讀寫的 dispatcher
 */
internal class ParityLedger(private val clock: Clock, private val dispatcher: CoroutineDispatcher) {

    /**
     * 在寫好 [dataset] 的暫存帳本上執行 [block]
     *
     * @param Result [block] 的結果型別
     * @param dataset 開始時的資料集
     * @param block 以開啟中的資料庫連線與帳本位置執行的工作
     * @return [block] 的回傳值
     * @throws AssertionError 資料集寫不進暫存帳本時
     */
    suspend fun <Result> withDataset(
        dataset: ParityDataset,
        block: suspend (DatabaseHandle, LedgerStorageLocation) -> Result,
    ): Result {
        val ledger = TemporaryLedger()
        val handle = DatabaseHandle(fileDriverFactory(), clock, dispatcher)
        try {
            handle.create(ledger.location)
            dataset.photoContents.forEach { (sha256, content) ->
                writeFile("${ledger.location.photosDirectory}/$sha256", content)
            }
            handle.write(dataset::insertInto).valueOrFail()
            return block(handle, ledger.location)
        } finally {
            handle.close()
            ledger.delete()
        }
    }
}
