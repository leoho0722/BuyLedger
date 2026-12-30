package com.leoho.buyledger.shared.network

import java.io.File

/**
 * `shared/backend-contract/` 的樣本
 *
 * @property directory 樣本的目錄；單元測試的工作目錄是模組的目錄
 */
internal class ContractSamples(private val directory: File = File("../backend-contract")) {

    /**
     * 讀取一份樣本
     *
     * @param path 相對於樣本目錄的路徑，例如 `future/error.json`
     * @return 樣本的全文
     */
    fun read(path: String): String = directory.resolve(path).readText()

    /**
     * 列出回應的樣本；每個回應在 `future/` 都有多了欄位的同名檔案，其他樣本沒有
     *
     * @return 檔名
     */
    fun responseNames(): Set<String> = directory
        .resolve("future")
        .listFiles { file -> file.extension == "json" }
        .orEmpty()
        .map { it.name }
        .toSet()
}
