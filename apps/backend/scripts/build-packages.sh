#!/bin/bash
# 編譯兩個函式並包成 Lambda 的 zip
#
# 用法：build-packages.sh 輸出目錄
# 內容相同就得到相同的 zip：不寫入提交與路徑，檔案時間固定，只改模板的部署就不會更換函式

# shellcheck source-path=SCRIPTDIR source=common.sh
source "$(dirname "$0")/common.sh"

mkdir -p "$1"
output=$(cd "$1" && pwd)
cd "$(dirname "$0")/.."
export TZ=UTC GOOS=linux GOARCH=arm64 CGO_ENABLED=0

for name in api refresh-rates; do
  # provided.al2023 執行 zip 根目錄的 bootstrap
  binary="$temporary/$name/bootstrap"
  mkdir -p "$temporary/$name"
  go build -trimpath -buildvcs=false -tags lambda.norpc -ldflags="-s -w" -o "$binary" "./cmd/$name"
  chmod 755 "$binary"
  touch -t 198001010000 "$binary"
  rm -f "$output/$name.zip"
  zip -q -X -j "$output/$name.zip" "$binary"
  hash=$(shasum -a 256 "$output/$name.zip" | cut -d ' ' -f 1)
  set_output "$(tr - _ <<<"$name")_sha256" "$hash"
  echo "$name.zip $hash"
done
