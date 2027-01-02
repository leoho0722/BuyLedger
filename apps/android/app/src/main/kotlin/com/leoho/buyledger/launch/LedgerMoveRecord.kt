package com.leoho.buyledger.launch

import com.leoho.buyledger.platform.replaceContent
import com.leoho.buyledger.platform.syncParentDirectory
import com.leoho.buyledger.shared.data.LaunchFailureReason
import java.io.File
import java.io.IOException
import java.nio.file.Files

/**
 * 一次還沒做完的移開
 *
 * @property directoryName 目標目錄的名稱，不含路徑
 * @property reason 移開之前帳本不能使用的原因，沒有做完時再說明一次
 */
data class LedgerMove(val directoryName: String, val reason: LaunchFailureReason)

/**
 * 保存 [LedgerMove] 的檔案；在移開之前寫好，中斷之後才能以同一個目標接著做
 *
 * @property file 紀錄檔，放在系統不會備份的目錄，還原之後才不會照著舊紀錄再移開一次
 */
class LedgerMoveRecord(private val file: File) {

    /**
     * 讀取還沒做完的移開
     *
     * 讀不出來時當作沒有紀錄：帳本還沒移開時會再顯示失敗畫面，已經移開時會建立空的帳本，兩種都不會遺失資料
     *
     * @return 還沒做完的移開；沒有紀錄，或內容不是目錄名稱與原因時為 `null`
     */
    fun read(): LedgerMove? {
        val lines = try {
            file.readLines()
        } catch (_: IOException) {
            return null
        }
        val directoryName = lines.getOrNull(0)?.takeIf(directoryNamePattern::matches) ?: return null
        val reason = lines.getOrNull(1)?.let(LaunchFailureReason::find) ?: return null
        return LedgerMove(directoryName, reason)
    }

    /**
     * 記下目標與原因，取代原本的紀錄；寫到一半中斷時不留下不完整的紀錄
     *
     * @param move 要做的移開
     * @throws IOException 寫不進去時
     */
    fun write(move: LedgerMove) = file.replaceContent("${move.directoryName}\n${move.reason.name}\n")

    /**
     * 刪除紀錄；成功時斷電後也不會再出現，否則下次啟動會移走正在使用的帳本
     *
     * @return 紀錄已經不在時為 `true`，包括原本就沒有；刪不掉，或刪除沒有寫進儲存裝置時為 `false`
     */
    fun delete(): Boolean = try {
        if (Files.deleteIfExists(file.toPath())) file.syncParentDirectory()
        true
    } catch (_: IOException) {
        false
    }

    /** 紀錄的格式 */
    private companion object {

        /** 目錄名稱可以使用的字元；不含路徑分隔字元與 `.` */
        val directoryNamePattern = Regex("[0-9A-Za-z-]+")
    }
}
