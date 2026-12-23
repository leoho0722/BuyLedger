package com.leoho.buyledger.shared.data

/** 標示會建立或清空帳本的操作；只有負責匯入與重設的模組可以使用 */
@RequiresOptIn(message = "會建立或清空帳本，只有負責匯入與重設的模組可以使用")
@Retention(AnnotationRetention.BINARY)
@Target(AnnotationTarget.FUNCTION)
public annotation class LedgerLifecycleApi
