#!/bin/bash
# 依內容決定原始碼的修改時間，讓還原的建置產物可以沿用
#
# checkout 會把所有檔案的修改時間設成現在，Xcode 以修改時間判斷檔案有沒有變，就會全部重新編譯。
# 這裡以檔案內容的雜湊換算修改時間：內容相同時間就相同，內容改變時間就改變。
#
# 用法：stamp-source-mtimes.sh [沒有加入版控的檔案...]
set -euo pipefail

{
  git -c core.quotepath=off ls-files apps/ios shared
  if [ "$#" -gt 0 ]; then printf '%s\n' "$@"; fi
} | while IFS= read -r file; do
  if [ -f "$file" ] && [ ! -L "$file" ]; then printf '%s\n' "$file"; fi
done > "${RUNNER_TEMP:-/tmp}/source-files.txt"

# 取雜湊的前 7 碼當作從 2000-01-01 起算的秒數，範圍約 8 年半，不會是未來的時間
git hash-object --stdin-paths < "${RUNNER_TEMP:-/tmp}/source-files.txt" \
  | paste - "${RUNNER_TEMP:-/tmp}/source-files.txt" \
  | perl -F'\t' -lane '
      my $time = 946684800 + hex(substr($F[0], 0, 7));
      utime($time, $time, $F[1]) or die "無法設定修改時間：$F[1]\n";
      END { print "已設定 $. 個檔案的修改時間" }
    '
