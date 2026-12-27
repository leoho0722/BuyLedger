# 錯誤紀錄以 reducer 的類別名稱指出是哪一個畫面，名稱不可以被縮短
-keepnames class * implements com.leoho.buyledger.shared.presentation.Reducer

# 當機紀錄要有檔案名稱與行號，才能以 mapping 還原成原始碼的位置
-keepattributes SourceFile,LineNumberTable

# 紀錄只寫例外的類別名稱與代碼，名稱被縮短就看不出原因
-keepnames class * extends java.lang.Exception
