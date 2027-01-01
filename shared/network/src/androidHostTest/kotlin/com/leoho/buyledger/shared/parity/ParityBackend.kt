package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.network.makeBackendEngine
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpStatusCode
import java.io.IOException

/** 依案例回應的模擬後端，連線中斷的請求也計數 */
internal class ParityBackend private constructor() {

    /** 送到後端的請求次數；engine 自己的紀錄只有完成的請求 */
    var requestCount = 0
        private set

    /** 交給用戶端的 engine */
    lateinit var engine: MockEngine
        private set

    /** 建立模擬後端 */
    companion object {

        /**
         * 每個請求都得到相同的回應
         *
         * @param response 案例的回應；`null` 代表連線中斷
         * @return 還沒有收到請求的模擬後端
         */
        suspend fun answering(response: ParityHttpResponse?): ParityBackend = answering { response }

        /**
         * 依請求的順序回應
         *
         * @param response 由從 0 開始的順序取得回應；`null` 代表連線中斷
         * @return 還沒有收到請求的模擬後端
         */
        suspend fun answering(response: (Int) -> ParityHttpResponse?): ParityBackend = ParityBackend().apply {
            engine = makeBackendEngine {
                val index = requestCount
                // 先計數：案例沒有準備的請求也要看得出多送了一次
                requestCount += 1
                val answer = response(index) ?: throw IOException("連線中斷")
                respond(answer.body, HttpStatusCode.fromValue(answer.statusCode))
            }
        }
    }
}
