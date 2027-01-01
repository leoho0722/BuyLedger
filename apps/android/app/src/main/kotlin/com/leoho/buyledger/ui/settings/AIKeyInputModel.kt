package com.leoho.buyledger.ui.settings

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel

/** 輸入中的自填金鑰；只留在記憶體，旋轉後還在，App 的行程結束後就沒有了 */
class AIKeyInputModel : ViewModel() {

    /** 目前輸入的文字，不寫進保存的畫面狀態與紀錄 */
    var text: String by mutableStateOf("")
}
