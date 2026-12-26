#!/bin/bash
# 試驗用：量測建置與測試各花多久，不合併
set -uo pipefail
args=(--extra-args "-only-testing:BuyLedgerTests${ONLY:-}")
for f in apps/ios/BuyLedgerTests/SnapshotTests/Snapshot*Tests.swift; do
  args+=(--extra-args "-skip-testing:BuyLedgerTests/$(basename "$f" .swift)")
done
for n in OrdersFeaturePerformanceTests OrdersFeatureFilterSheetPerformanceTests SharedLedgerPerformanceTests; do
  args+=(--extra-args "-skip-testing:BuyLedgerTests/$n")
done
args+=(--extra-args "-parallel-testing-enabled" --extra-args "NO" --extra-args "-enableCodeCoverage" --extra-args "NO")
args+=(--extra-args "-showBuildTimingSummary")
for s in "$@"; do args+=(--extra-args "$s"); done
sysctl -n hw.ncpu hw.memsize
( while true; do echo "== $(date +%H:%M:%S) $(sysctl -n vm.loadavg vm.swapusage | tr '\n' ' ')"; memory_pressure -Q | tail -1 | grep -oE '[0-9]+%'; ps -Ao pcpu,comm -r 2>/dev/null | sed -n 2,8p | awk '{n=split($0,a,"/"); printf "%s%% %s | ", $1, (n>1?a[n]:$2)} END{print ""}'; sleep 30; done ) > "$RUNNER_TEMP/mem.log" 2>&1 &
sampler=$!
stamp() { perl -MPOSIX -ne 'BEGIN{$|=1} print strftime("%H:%M:%S ",localtime).$_'; }
if [ "${BOOT:-}" = late ]; then
  mobilebuildmcp simulator build --build-for-testing --test-products-path "$RUNNER_TEMP/products.xctestproducts" \
    --project-path apps/ios/BuyLedger.xcodeproj --scheme BuyLedger \
    --simulator-id "$SIM_ID" --derived-data-path "$RUNNER_TEMP/dd" "${args[@]}" --output raw 2>&1 | stamp > "$RUNNER_TEMP/raw.log"
  .github/scripts/boot-quiet-simulator.sh "$SIM_ID" 2>&1 | stamp | tee -a "$RUNNER_TEMP/raw.log"
  mobilebuildmcp simulator test --test-products-path "$RUNNER_TEMP/products.xctestproducts" \
    --simulator-id "$SIM_ID" "${args[@]}" --output raw 2>&1 | stamp >> "$RUNNER_TEMP/raw.log"
  code=${PIPESTATUS[0]}
else
  mobilebuildmcp simulator test --project-path apps/ios/BuyLedger.xcodeproj --scheme BuyLedger \
    --simulator-id "$SIM_ID" --derived-data-path "$RUNNER_TEMP/dd" "${args[@]}" --output raw 2>&1 | stamp > "$RUNNER_TEMP/raw.log"
  code=${PIPESTATUS[0]}
fi
kill "$sampler"
L="$RUNNER_TEMP/raw.log"
echo "##### 行數與里程碑"; wc -l "$L"
sed -n '1p;$p' "$L" | cut -c1-200
grep -nE '個背景服務|error: |Resolve Package|Resolved source packages|Build description|BUILD SUCCEEDED|TEST BUILD|TEST EXECUTE|Test run started|Test run with|BUILD SUCCESSFUL|PhaseScriptExecution|Testing started|Test Suite .All tests' "$L" | cut -c1-220 | head -60
echo "##### 每分鐘的主要工作"
awk '{m=substr($1,1,5); c[m" "$2]++} END{for(k in c) if(c[k]>=8) print k, c[k]}' "$L" | grep -E ' (Swift[A-Za-z]*|Compile[A-Za-z]*|Ld|Libtool|ScanDependencies|Clang[A-Za-z]*|CodeSign|CopySwiftLibs|✔|◇|Test) ' | sort | head -150
echo "##### 建置時間摘要"; grep -A45 'Build Timing Summary' "$L" | cut -c1-160 | head -100
echo "##### 編譯快取"; grep -iE 'cache (hit|miss)|cacheable tasks|hits \(' "$L" | tail -5 | cut -c1-200
X=$(ls -dt ~/Library/Developer/MobileBuildMCP/workspaces/*/result-bundles/*.xcresult | head -1)
mkdir -p "$RUNNER_TEMP/out"; cp "$L" "$RUNNER_TEMP/mem.log" "$RUNNER_TEMP/out/"; cp -R "$X" "$RUNNER_TEMP/out/"
echo "##### 建置完到測試開始"; awk '/TEST BUILD SUCCEEDED/{f=1} f' "$L" | head -40 | cut -c1-220
echo "##### 記憶體"; cut -c1-240 "$RUNNER_TEMP/mem.log"
echo "##### 測試結果"
xcrun xcresulttool get test-results summary --path "$X" | jq -c '.testFailures[]?|{testName,failureText}' | cut -c1-400
xcrun xcresulttool get test-results summary --path "$X" | jq -c '{result,totalTestCount,passedTests,failedTests,skippedTests,seconds:(.finishTime-.startTime)}'
xcrun xcresulttool get test-results tests --path "$X" > "$RUNNER_TEMP/tests.json"
jq -r '[..|objects|select(.nodeType=="Test Case")|{n:.name,d:(.durationInSeconds//0)}]|sort_by(-.d)|"測試合計 \((map(.d)|add)|floor)s",(.[0:25][]|"  \(.d*10|floor/10)s \(.n)")' "$RUNNER_TEMP/tests.json"
jq -r '[..|objects|select(.nodeType=="Test Suite")|{n:.name,d:([..|objects|select(.nodeType=="Test Case")|.durationInSeconds//0]|add//0)}]|sort_by(-.d)|.[0:25][]|"  suite \(.d|floor)s \(.n)"' "$RUNNER_TEMP/tests.json"
D="$RUNNER_TEMP/dd"
du -sh "$D"/* 2>/dev/null; du -sh "$RUNNER_TEMP/cas" 2>/dev/null
du -sh "$RUNNER_TEMP"/dd/SourcePackages/* shared/.gradle shared/*/build ~/.gradle/caches/* 2>/dev/null
exit "$code"
