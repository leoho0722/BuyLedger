#!/bin/bash
# 開啟模擬器，並移除與 App 測試無關的背景服務
#
# 第一次開機的模擬器會同時啟動小工具、Siri、健康、推播等服務，在只有 3 核心的 runner 上
# 和測試搶 CPU 十幾分鐘，讓測試變慢，也會讓個別測試停頓到超過時限。
# 只影響這次開機，重新開機後服務會恢復。
#
# 用法：boot-quiet-simulator.sh <模擬器識別碼>
set -euo pipefail

simulator_id="$1"

# App 用到的通知、定位、照片、鑰匙圈與 StoreKit 等服務不在清單內
services=(
  # 記錄串流與推播：測試期間持續占用 CPU，測試輸出不經過它們
  diagnosticd apsd
  # 小工具與即時動態
  chronod liveactivitiesd
  # Siri、搜尋與建議
  assistantd assistant_service corespeechd siriactionsd siriinferenced siriknowledged
  suggestd parsecd parsec-fbf searchd spotlightknowledged spotlightknowledged.updater
  # 裝置端模型與媒體分析
  mlhostd mlruntimed modelcatalogd modelmanagerd generativeexperiencesd
  intelligenceplatformd intelligencecontextd intelligenceflowd intelligencetasksd
  knowledgeconstructiond mediaanalysisd mediaanalysisd.service photoanalysisd triald
  # 其他系統 App 的背景工作
  healthd healthappd healthcontentd healthrecordsd fitcore fitnesscoachingd homed tipsd newsd
  weatherd gamed itunesstored appstored managedappdistributiond ScreenTimeAgent
  identityservicesd companiond coreidvd passd dataaccess.dataaccessd exchangesyncd email.maild
  SafariBookmarksSyncAgent nanoregistryd nanotimekitcompaniond Maps.mapssyncd videosubscriptionsd
)

xcrun simctl boot "$simulator_id"
# 系統版本不同時清單內的服務可能不存在，不影響測試，所以忽略個別失敗
printf '%s\n' "${services[@]}" \
  | xargs -P 8 -I '{}' xcrun simctl spawn "$simulator_id" \
      launchctl bootout "user/foreground/com.apple.{}" > /dev/null 2>&1 || true
xcrun simctl bootstatus "$simulator_id" > /dev/null

remaining=$(xcrun simctl spawn "$simulator_id" launchctl list | awk '{print $3}')
left=0
for service in "${services[@]}"; do
  if grep -qx "com.apple.$service" <<< "$remaining"; then
    left=$((left + 1))
  fi
done
echo "已移除 $((${#services[@]} - left)) 個背景服務，$left 個還在"
if [ "$left" -eq "${#services[@]}" ]; then
  echo "::warning::沒有移除任何模擬器背景服務，測試可能變慢"
fi
