package com.leoho.buyledger.platform.backend

import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.engine.okhttp.OkHttp
import java.util.concurrent.TimeUnit

/** 等待下一段資料的上限；模型思考較久時，預設的 10 秒會讓 AI 摘要失敗 */
private const val READ_TIMEOUT_SECONDS = 60L

/**
 * 建立整個 App 共用的 HTTP engine
 *
 * 不加會記錄標頭的 interceptor，標頭有 App Check token 與供應商的憑證 (金鑰或短效 token)。engine 預設不跟隨轉址，維持預設值
 *
 * 建置時的 Performance 外掛是唯一的例外，它只讀去掉 query 的網址、方法、大小、狀態碼、內容類型與時間
 *
 * 連線在閒置時被伺服器關閉時，OkHttp 會自己以新的連線再送一次；關閉它的話，App 閒置後的第一個請求容易失敗
 *
 * @return 和行程同壽命的 engine
 */
internal fun makeHttpEngine(): HttpClientEngine = OkHttp.create {
    config { readTimeout(READ_TIMEOUT_SECONDS, TimeUnit.SECONDS) }
}
