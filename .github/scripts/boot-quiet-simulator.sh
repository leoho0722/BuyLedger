#!/bin/bash
# 停用與 App 測試無關的背景服務，再開啟模擬器
#
# 第一次開機的模擬器會同時啟動小工具、Siri、健康、推播等服務，在只有 3 核心的 runner 上
# 和測試搶 CPU 十幾分鐘，讓測試變慢，也會讓個別測試停頓到超過時限。
# 停用後重新開機仍有效；要恢復時，關機後刪除下方的 disabled.plist。
#
# 用法：boot-quiet-simulator.sh <模擬器識別碼>
set -euo pipefail

simulator_id="$1"

# App 用到的通知、定位、照片、鑰匙圈與 StoreKit 等服務不在清單內。
# nanoregistryd、nanotimekitcompaniond、Maps.mapssyncd、videosubscriptionsd 一起停用時，第一次開機會卡住，
# 所以也不列入；增加服務後，先以 `simctl erase` 清空的模擬器確認能開機
services=(
  # 記錄串流與推播：測試期間持續占用 CPU，測試輸出不經過它們
  diagnosticd apsd
  # 桌布、小工具與即時動態
  PosterBoard contacts.postersyncd chronod liveactivitiesd
  # Siri、搜尋與建議
  assistantd assistant_service corespeechd siriactionsd siriinferenced siriknowledged sirittsd
  suggestd parsecd parsec-fbf searchd spotlightknowledged spotlightknowledged.updater
  # 裝置端模型與媒體分析
  mlhostd mlruntimed modelcatalogd modelmanagerd generativeexperiencesd
  intelligenceplatformd intelligencecontextd intelligenceflowd intelligencetasksd
  knowledgeconstructiond mediaanalysisd mediaanalysisd.service photoanalysisd triald
  # 其他系統 App 的背景工作
  healthd healthappd healthcontentd healthrecordsd fitcore fitnesscoachingd homed tipsd newsd
  weatherd gamed itunesstored appstored amsengagementd managedappdistributiond ScreenTimeAgent
  identityservicesd companiond coreidvd passd dataaccess.dataaccessd exchangesyncd email.maild
  SafariBookmarksSyncAgent
)

# 開機後才移除已經太晚：擴充程式同時啟動時負載會衝到數百，移除的指令也排不到。
# 模擬器的 launchd 開機時會讀這份停用清單，`launchctl disable` 也是寫到這裡
state_directory="/private/var/tmp/com.apple.CoreSimulator.SimDevice.$simulator_id"
mkdir -p "$state_directory"
chmod 700 "$state_directory"
{
  echo '<?xml version="1.0" encoding="UTF-8"?>'
  echo '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">'
  echo '<plist version="1.0"><dict>'
  printf '<key>com.apple.%s</key><true/>\n' "${services[@]}"
  echo '</dict></plist>'
} > "$state_directory/disabled.plist"

xcrun simctl boot "$simulator_id"
xcrun simctl bootstatus "$simulator_id" > /dev/null

# 清單的位置或格式沒有公開文件，換 Xcode 版本後可能失效；失效時測試仍能執行，只是變慢
disabled_count=$(xcrun simctl spawn "$simulator_id" launchctl print-disabled system | grep -c '=> disabled' || true)
echo "已停用 $disabled_count 個背景服務"
if [ "$disabled_count" -lt "${#services[@]}" ]; then
  echo "::warning::清單有 ${#services[@]} 個服務，只停用了 $disabled_count 個，測試可能變慢"
fi
