#!/bin/bash
#
# 盤點從裝置備份取出的 BuyLedger.store，只輸出筆數與分布，不輸出任何訂單內容
#
# 先把 store 複製到暫存目錄再查詢，取出的副本只被讀取；暫存目錄在結束時刪除
# 金額欄位在 SQLite 是整數或浮點數，內嵌的費用與商品是 JSON，照片與字串清單是 binary plist
# 變數後面緊接全形字元時要寫成 `${name}`：bash 3.2 會把多位元組字元併入變數名而展開成空字串

set -euo pipefail

usage() {
    cat <<'USAGE'
用法：apps/ios/scripts/legacy-store-audit.sh <store 路徑>
  <store 路徑>  從備份取出的 BuyLedger.store；同目錄有 -wal 時會一併讀取
  -h, --help    顯示此說明

不接受 App container 內的路徑 (/Containers/Data/Application/)，請先複製出來
USAGE
}

fail() {
    echo "❌ $*" >&2
    exit 1
}

# SwiftData 的實體，表名為 Z 加上大寫的實體名
readonly ENTITIES=(
    CampaignRecord CampaignReminderRecord CategoryRecord CurrencyMetadataRecord FeeItemRecord
    OrderRecord OrderSourceRecord PaymentMethodRecord ReconciliationStatusRecord
)

# 以名稱當識別的實體
readonly NAMED_ENTITIES=(
    OrderSourceRecord CategoryRecord PaymentMethodRecord ReconciliationStatusRecord FeeItemRecord
    CampaignRecord
)

readonly AMOUNT_COLUMNS=(
    ZITEMCOST ZDOMESTICSHIPPING ZINTERNATIONALSHIPPING ZFOREIGNDOMESTICSHIPPING ZCHARGEDAMOUNT
    ZCARDLESSDEDUCTIONAMOUNT ZCARDLESSSUPPLEMENTAMOUNT
)

# 內嵌的 Codable 欄位，寫成「實體.欄位」
readonly EMBEDDED_COLUMNS=(
    OrderRecord.ZITEMS OrderRecord.ZFEEENTRIES OrderRecord.ZCATEGORIES OrderRecord.ZCAMPAIGNNAMES
    OrderRecord.ZMERGEDSOURCEIDS OrderRecord.ZPHOTOS OrderSourceRecord.ZFEES
    OrderSourceRecord.ZACCEPTEDPAYMENTMETHODS
)

# 現行列舉的 raw value，由 LegacyStoreAuditScriptTests 確認和 Swift 相同
readonly ORDER_STATUS_VALUES="quoting confirmed purchased shipping partiallyArrived arrived delivered pickedUp cancelled merged"
readonly CUSTOMER_TIER_VALUES="new regular vip"
readonly CAMPAIGN_STATUS_VALUES="ongoing closed"
readonly PAYMENT_RECEIPT_STATUS_VALUES="pending received"
readonly FEE_CALCULATION_VALUES="fixedAmount rate"
readonly FEE_RATE_BASE_VALUES="foreignCardPayment chargedAmount"
readonly FEE_ROUNDING_VALUES="unrounded roundUp roundHalfUp roundDown"
readonly FEE_ENTRY_ORIGIN_VALUES="orderSource paymentMethod other"

# 取得實體的表名
table_of() {
    echo "Z$(echo "$1" | tr '[:lower:]' '[:upper:]')"
}

# 查詢失敗時在原本的位置輸出「無法離線計算」並留下記號，由腳本結尾改以失敗結束
query() {
    if ! sqlite3 -readonly -noheader -list -separator ' ' "$WORK_STORE" "$1" 2>>"$QUERY_ERRORS"; then
        echo "無法離線計算"
        echo "查詢失敗：$1" >>"$QUERY_ERRORS"
    fi
}

# 把以空白分隔的值寫成 SQL 的清單
sql_list() {
    local joined="" value
    for value in $1; do
        joined="${joined:+$joined, }'$value'"
    done
    echo "$joined"
}

# 把「值 筆數」的多列結果接成一行；沒有資料列時輸出「無資料」
join_counts() {
    awk -v unit="$1" '
        /無法離線計算/ { print; failed = 1; exit }
        { printf "%s%s%s %s 筆", (NR > 1 ? "、" : ""), $1, unit, $2 }
        END { if (failed) exit; if (NR == 0) printf "無資料"; printf "\n" }
    '
}

# 儲存成 JSON 的內嵌欄位逐一展開的 SQL 來源；不是 JSON 的資料列略過，由儲存型別一節回報
json_entries_source() {
    local table="$1" column="$2"
    echo "(SELECT CAST(${column} AS TEXT) AS document FROM ${table}
           WHERE ${column} IS NOT NULL AND json_valid(CAST(${column} AS TEXT))) AS source,
          json_each(source.document) AS entry"
}

fee_entries_source() {
    json_entries_source ZORDERRECORD ZFEEENTRIES
}

# 數值文字的小數位數；科學記號另外標示
decimal_places() {
    echo "CASE
            WHEN instr(lower($1), 'e') > 0 THEN '科學記號'
            WHEN instr($1, '.') = 0 THEN '0'
            ELSE CAST(length(rtrim(substr($1, instr($1, '.') + 1), '0')) AS TEXT)
          END"
}

# 對不到現行 raw value 的筆數；第二個參數是資料來源，第三個是取值的 SQL
print_unknown_values() {
    local label="$1" source="$2" expression="$3" values="$4"
    echo "- ${label}：$(query "
        SELECT count(*) FROM ${source}
        WHERE ${expression} IS NULL OR ${expression} NOT IN ($(sql_list "$values"));
    ") 筆"
}

print_row_counts() {
    local entity
    echo "## 各實體的筆數"
    for entity in "${ENTITIES[@]}"; do
        echo "- ${entity}：$(query "SELECT count(*) FROM $(table_of "$entity");") 筆"
    done
}

print_duplicates() {
    local entity table
    echo "## 重複的識別碼與名稱"
    for entity in OrderRecord CampaignRecord; do
        table="$(table_of "$entity")"
        echo "- ${entity} 的 ZID：$(query "
            SELECT count(*) || ' 個編號重複，共多出 ' || coalesce(sum(copies - 1), 0)
                || ' 筆，同一編號最多 ' || coalesce(max(copies), 1) || ' 筆'
            FROM (SELECT count(*) AS copies FROM ${table} GROUP BY ZID HAVING count(*) > 1);
        ")"
    done
    for entity in "${NAMED_ENTITIES[@]}"; do
        table="$(table_of "$entity")"
        echo "- ${entity} 的 ZNAME：$(query "
            SELECT '完全相同 ' || count(*) || ' 組'
                || coalesce(' (名稱長度 ' || group_concat(size, '、') || ')', '')
            FROM (SELECT length(ZNAME) AS size FROM ${table} GROUP BY ZNAME HAVING count(*) > 1);
        ")，$(query "
            SELECT '只差英文大小寫 ' || count(*) || ' 組'
                || coalesce(' (名稱長度 ' || group_concat(size, '、') || ')', '')
            FROM (
                SELECT length(ZNAME) AS size FROM ${table}
                GROUP BY lower(ZNAME) HAVING count(DISTINCT ZNAME) > 1
            );
        ")"
    done
    for entity in OrderRecord CampaignRecord; do
        echo "- ${entity} 的空白 ZID：$(query "
            SELECT count(*) FROM $(table_of "$entity") WHERE trim(coalesce(ZID, '')) = '';
        ") 筆"
    done
    for entity in "${NAMED_ENTITIES[@]}"; do
        echo "- ${entity} 的空白 ZNAME：$(query "
            SELECT count(*) FROM $(table_of "$entity") WHERE trim(coalesce(ZNAME, '')) = '';
        ") 筆"
    done
    print_mixed_unicode_names
}

# 把訂單內存成 binary plist 的字串清單逐筆轉成一行一個字串；讀不出來時輸出「無法離線計算」
plist_strings() {
    local column="$1" keys key plist="$WORK_DIR/strings.plist"
    keys="$(query "SELECT Z_PK FROM ZORDERRECORD WHERE ${column} IS NOT NULL;")"
    if [ "$keys" = "無法離線計算" ]; then
        echo "$keys"
        return
    fi
    for key in $keys; do
        query "SELECT writefile('$plist', ${column}) FROM ZORDERRECORD WHERE Z_PK = $key;" >/dev/null
        if plutil -convert xml1 -o "$plist.xml" "$plist" >/dev/null 2>&1; then
            # &amp; 要最後還原，否則 &amp;lt; 會變成 <
            sed -n 's/^[[:space:]]*<string>\(.*\)<\/string>$/\1/p' "$plist.xml" \
                | sed -e 's/&lt;/</g' -e 's/&gt;/>/g' -e 's/&amp;/\&/g'
        else
            echo "無法離線計算"
        fi
    done
}

# 同一個字可以用不同的 Unicode 形式儲存 (例如「が」)，畫面相同但位元組不同；統一形式後再找出重複
print_mixed_unicode_names() {
    local entity names="$WORK_DIR/names" count
    {
        for entity in "${NAMED_ENTITIES[@]}"; do
            query "SELECT ZNAME FROM $(table_of "$entity") WHERE ZNAME IS NOT NULL;"
        done
        query "
            SELECT ZNAME FROM ZORDERRECORD
            UNION SELECT ZORDERSOURCE FROM ZORDERRECORD
            UNION SELECT ZPAYMENTMETHOD FROM ZORDERRECORD
            UNION SELECT ZRECONCILIATIONSTATUS FROM ZORDERRECORD
            UNION SELECT entry.value ->> '\$.name' FROM $(fee_entries_source);
        "
        plist_strings ZCATEGORIES
        plist_strings ZCAMPAIGNNAMES
    } | LC_ALL=C sort -u >"$names"
    if grep -q "^無法離線計算$" "$names"; then
        echo "無法離線計算：名稱的 Unicode 形式" >>"$QUERY_ERRORS"
        count="無法離線計算"
    else
        # 用 perl 統一形式：iconv 的 UTF-8-MAC 遇到 emoji 或罕用字會失敗
        # shellcheck disable=SC2016 # 變數屬於 perl
        count="$(perl -CSD -MUnicode::Normalize -ne '
            chomp; $spellings{NFC($_)}++;
            END { print scalar(grep { $_ > 1 } values %spellings) }
        ' "$names" 2>>"$QUERY_ERRORS")" || {
            echo "無法離線計算：名稱的 Unicode 形式" >>"$QUERY_ERRORS"
            count="無法離線計算"
        }
    fi
    echo "- 畫面相同但 Unicode 形式不同的名稱 (含訂單引用的名稱與客戶姓名)：${count} 組"
}

# 日期存成自 2001-01-01 起算的秒數；整毫秒相同但完整精度不同時，改存整毫秒後的排列可能改變
print_dates() {
    local pair entity column
    echo "## 相同的日期"
    for pair in OrderRecord.ZDATE CampaignRecord.ZOPENDATE; do
        entity="${pair%%.*}"
        column="${pair#*.}"
        echo "- ${pair}：$(query "
            SELECT '日期相同 ' || count(*) || ' 組' FROM (
                SELECT 1 FROM $(table_of "$entity") GROUP BY ${column} HAVING count(*) > 1
            );
        ")，$(query "
            SELECT '同一毫秒內但日期不同 ' || count(*) || ' 組' FROM (
                SELECT 1 FROM $(table_of "$entity")
                GROUP BY CAST(floor(${column} * 1000) AS INTEGER)
                HAVING count(DISTINCT ${column}) > 1
            );
        ")"
    done
}

# 費用不是 JSON 的訂單讀不到費用內容，明確列出筆數，不讓它看起來像沒有費用
print_unreadable_fee_entries() {
    local count
    count="$(query "
        SELECT count(*) FROM ZORDERRECORD
        WHERE ZFEEENTRIES IS NOT NULL AND NOT json_valid(CAST(ZFEEENTRIES AS TEXT));
    ")"
    if [ "$count" != 0 ]; then
        echo "- 無法離線計算：${count} 筆訂單的費用不是 JSON，本節的訂單費用不含這些訂單"
    fi
}

print_unknown_raw_values() {
    local entries
    entries="$(fee_entries_source)"
    echo "## 對不到現行列舉的 raw value"
    print_unreadable_fee_entries
    print_unknown_values "訂單狀態" ZORDERRECORD ZSTATUS "$ORDER_STATUS_VALUES"
    print_unknown_values "收款狀態" ZORDERRECORD ZPAYMENTRECEIPTSTATUS \
        "$PAYMENT_RECEIPT_STATUS_VALUES"
    print_unknown_values "客戶分級" ZORDERRECORD ZTIER "$CUSTOMER_TIER_VALUES"
    print_unknown_values "開團狀態" ZCAMPAIGNRECORD ZSTATUSRAW "$CAMPAIGN_STATUS_VALUES"
    print_unknown_values "訂單費用的計算方式" "$entries" \
        "entry.value ->> '\$.calculation'" "$FEE_CALCULATION_VALUES"
    print_unknown_values "訂單費用的比例基準" "$entries" \
        "entry.value ->> '\$.rateBase'" "$FEE_RATE_BASE_VALUES"
    print_unknown_values "訂單費用的取整方式" "$entries" \
        "entry.value ->> '\$.rounding'" "$FEE_ROUNDING_VALUES"
    print_unknown_values "訂單費用的來源" "$entries" \
        "entry.value ->> '\$.origin'" "$FEE_ENTRY_ORIGIN_VALUES"
    print_unknown_values "費用項目的計算方式" ZFEEITEMRECORD ZCALCULATION "$FEE_CALCULATION_VALUES"
    print_unknown_values "費用項目的比例基準" ZFEEITEMRECORD ZRATEBASE "$FEE_RATE_BASE_VALUES"
    print_unknown_values "費用項目的取整方式" ZFEEITEMRECORD ZROUNDING "$FEE_ROUNDING_VALUES"
}

print_storage_formats() {
    local column table name
    echo "## 儲存型別"
    for column in "${AMOUNT_COLUMNS[@]}"; do
        echo "- OrderRecord.${column}：$(query "
            SELECT typeof(${column}), count(*) FROM ZORDERRECORD GROUP BY 1 ORDER BY 1;
        " | join_counts "")"
    done
    for column in "${EMBEDDED_COLUMNS[@]}"; do
        table="$(table_of "${column%%.*}")"
        name="${column#*.}"
        echo "- ${column}：$(query "
            SELECT CASE
                WHEN ${name} IS NULL THEN 'null'
                WHEN hex(substr(${name}, 1, 6)) = '62706C697374' THEN 'binary-plist'
                WHEN json_valid(CAST(${name} AS TEXT)) THEN 'JSON'
                ELSE '其他格式'
            END, count(*) FROM ${table} GROUP BY 1 ORDER BY 1;
        " | join_counts "")"
    done
}

print_decimal_places() {
    local column text="quote(amount)" entries rate source_fees method_fees
    entries="$(fee_entries_source)"
    source_fees="$(json_entries_source ZORDERSOURCERECORD ZFEES)"
    method_fees="$(json_entries_source ZORDERSOURCERECORD ZACCEPTEDPAYMENTMETHODS),
        json_each(entry.value, '\$.fees') AS fee"
    rate="(SELECT entry.value -> '\$.value' AS amount FROM ${entries}
           WHERE entry.value ->> '\$.calculation' = 'rate')"
    echo "## 小數位數"
    for column in "${AMOUNT_COLUMNS[@]}"; do
        echo "- OrderRecord.${column}：$(query "
            SELECT $(decimal_places "$text"), count(*)
            FROM (SELECT ${column} AS amount FROM ZORDERRECORD WHERE ${column} IS NOT NULL)
            GROUP BY 1 ORDER BY CAST($(decimal_places "$text") AS INTEGER);
        " | join_counts " 位")"
    done
    echo "- 有效數字超過 15 位的金額：$(
        for column in "${AMOUNT_COLUMNS[@]}"; do
            query "
                SELECT count(*) FROM ZORDERRECORD
                WHERE length(ltrim(replace(replace(quote(${column}), '.', ''), '-', ''), '0')) > 15;
            "
        done | awk '
            /無法離線計算/ { failed = 1 }
            { total += $1 }
            END { print (failed ? "無法離線計算" : total + 0) }
        '
    ) 筆"
    print_unreadable_fee_entries
    echo "- 訂單費率：$(query "
        SELECT $(decimal_places amount), count(*) FROM ${rate}
        GROUP BY 1 ORDER BY CAST($(decimal_places amount) AS INTEGER);
    " | join_counts " 位")"
    echo "- 訂單費率 5 到 14 位：$(query "
        SELECT count(*) FROM ${rate}
        WHERE CAST($(decimal_places amount) AS INTEGER) BETWEEN 5 AND 14;
    ") 筆"
    echo "- 訂單費率 15 位以上 (過去合併留下的長小數)：$(query "
        SELECT count(*) FROM ${rate}
        WHERE CAST($(decimal_places amount) AS INTEGER) >= 15
            OR $(decimal_places amount) = '科學記號';
    ") 筆"
    echo "- 費用項目的預設值：$(query "
        SELECT $(decimal_places "$text"), count(*)
        FROM (SELECT ZDEFAULTVALUE AS amount FROM ZFEEITEMRECORD WHERE ZDEFAULTVALUE IS NOT NULL)
        GROUP BY 1 ORDER BY CAST($(decimal_places "$text") AS INTEGER);
    " | join_counts " 位")"
    echo "- 訂單來源的費用值：$(query "
        SELECT $(decimal_places amount), count(*)
        FROM (SELECT entry.value -> '\$.value' AS amount FROM ${source_fees})
        GROUP BY 1 ORDER BY CAST($(decimal_places amount) AS INTEGER);
    " | join_counts " 位")"
    echo "- 訂單來源搭配付款方式的費用值：$(query "
        SELECT $(decimal_places amount), count(*)
        FROM (SELECT fee.value -> '\$.value' AS amount FROM ${method_fees})
        GROUP BY 1 ORDER BY CAST($(decimal_places amount) AS INTEGER);
    " | join_counts " 位")"
}

# SQLite 讀不到 binary plist 的內容，逐筆交給系統的 plutil 轉成 XML，只計算張數與位元組
print_photos() {
    local keys key sizes="$WORK_DIR/photo-sizes" plist="$WORK_DIR/photos.plist"
    local orders=0 unreadable=0
    : >"$sizes"
    echo "## 照片"
    keys="$(query "SELECT Z_PK FROM ZORDERRECORD WHERE ZPHOTOS IS NOT NULL ORDER BY Z_PK;")"
    if [ "$keys" = "無法離線計算" ]; then
        echo "- ${keys}"
        return
    fi
    for key in $keys; do
        orders=$((orders + 1))
        query "SELECT writefile('$plist', ZPHOTOS) FROM ZORDERRECORD WHERE Z_PK = $key;" >/dev/null
        if ! plutil -convert xml1 -o "$plist.xml" "$plist" >/dev/null 2>&1; then
            unreadable=$((unreadable + 1))
            continue
        fi
        awk '
            /<data>/ { inside = 1; characters = 0; padding = 0; next }
            /<\/data>/ { inside = 0; print characters * 3 / 4 - padding; next }
            inside { gsub(/[ \t]/, ""); characters += length($0); padding += gsub(/=/, "") }
        ' "$plist.xml" | awk -v key="$key" '{ print key, $1 }' >>"$sizes"
    done
    if [ "$unreadable" -gt 0 ]; then
        echo "- 無法離線計算：${orders} 筆訂單中有 ${unreadable} 筆的照片讀不出來，以下不含這些訂單"
    fi
    awk '
        {
            count += 1; total += $2; if ($2 > largest) largest = $2
            if (++photos[$1] > most) most = photos[$1]
            if ((bytes[$1] += $2) > heaviest) heaviest = bytes[$1]
        }
        END {
            printf "- 張數：%d 張\n- 總位元組：%d\n- 單張最大位元組：%d\n", count, total, largest
            printf "- 單筆訂單最多張數：%d 張\n- 單筆訂單最大總位元組：%d\n", most, heaviest
        }
    ' "$sizes"
}

case "${1:-}" in
    -h | --help)
        usage
        exit 0
        ;;
    "")
        usage >&2
        exit 64
        ;;
esac
[ $# -eq 1 ] || fail "只接受一個 store 路徑"

STORE="$1"
[ -f "$STORE" ] || fail "找不到檔案：${STORE}"
# 連結的目標可能在 App container 內，下方的路徑檢查看不到
[ ! -L "$STORE" ] || fail "路徑是符號連結，請改用實際的檔案：${STORE}"
RESOLVED_STORE="$(cd "$(dirname "$STORE")" && pwd -P)/$(basename "$STORE")"
case "$STORE$RESOLVED_STORE" in
    */Containers/Data/Application/*)
        fail "路徑在 App container 內，請先把 store 複製出來再盤點：${STORE}"
        ;;
esac
readonly STORE RESOLVED_STORE

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
readonly WORK_DIR
readonly WORK_STORE="$WORK_DIR/audit.store"
readonly QUERY_ERRORS="$WORK_DIR/query-errors"
: >"$QUERY_ERRORS"

cp -c "$RESOLVED_STORE" "$WORK_STORE"
if [ -f "$RESOLVED_STORE-wal" ]; then
    cp -c "$RESOLVED_STORE-wal" "$WORK_STORE-wal"
fi
# 副本沿用來源的權限，來源唯讀時要先開放寫入才能併入 -wal
chmod u+w "$WORK_STORE"*
# 併入 -wal 並關閉 WAL 模式，之後才能不靠 -shm 以唯讀開啟
MESSAGE="$(sqlite3 "$WORK_STORE" "PRAGMA journal_mode = DELETE;" 2>&1)" \
    || fail "無法以 SQLite 開啟：${STORE} (${MESSAGE})"
MESSAGE="$(sqlite3 -readonly "$WORK_STORE" "PRAGMA quick_check(1);" 2>&1)" || true
[ "$MESSAGE" = ok ] || fail "store 已損毀，不能用來盤點：${STORE} (${MESSAGE})"
readonly MESSAGE

# 舊格式也缺少後來新增的資料表，所以先判斷格式再檢查資料表
if [ "$(query "SELECT count(*) FROM pragma_table_info('ZORDERRECORD') WHERE name = 'ZCARDFEERATE';")" != 0 ]
then
    fail "store 是 V18 以前的格式，先照 apps/ios/README.md「在模擬器上以副本試跑」以 2.5.0 升級一份複本再盤點"
fi

for entity in "${ENTITIES[@]}"; do
    if [ "$(query "SELECT count(*) FROM sqlite_master WHERE name = '$(table_of "$entity")';")" != 1 ]
    then
        fail "缺少資料表 ${entity}，這不是 V19 的 BuyLedger.store"
    fi
done

print_row_counts
echo
print_duplicates
echo
print_dates
echo
print_unknown_raw_values
echo
print_storage_formats
echo
print_decimal_places
echo
print_photos

if [ -s "$QUERY_ERRORS" ]; then
    echo >&2
    cat "$QUERY_ERRORS" >&2
    fail "有查詢失敗，標示「無法離線計算」的項目沒有結果"
fi
