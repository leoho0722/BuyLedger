package com.leoho.buyledger.launch

import com.leoho.buyledger.platform.deleteDurably
import com.leoho.buyledger.platform.replaceContent
import java.io.File
import java.io.IOException

/**
 * 保存這台裝置有沒有開啟過帳本的檔案；之後帳本不見時才分得出是遺失，還是第一次使用
 *
 * 使用者確認移開帳本或從空白帳本開始時刪除，新的帳本可以使用之後再建立
 *
 * @property file 紀錄檔，存在就代表開啟過，不看內容；放在系統不會備份的目錄，新裝置才會是第一次使用
 */
class LedgerOpenedRecord(private val file: File) {

    /**
     * 有沒有開啟過帳本
     *
     * @return 紀錄存在時為 `true`
     */
    fun exists(): Boolean = file.exists()

    /**
     * 記下已經開啟過帳本；已經記過時不再寫入
     *
     * @throws IOException 寫不進去時
     */
    fun write() {
        if (!exists()) file.replaceContent("")
    }

    /**
     * 刪除紀錄，代表使用者同意沒有帳本時建立空的帳本
     *
     * @return 紀錄已經不在時為 `true`，包括原本就沒有；刪不掉，或刪除沒有寫進儲存裝置時為 `false`
     */
    fun delete(): Boolean = file.deleteDurably()
}
