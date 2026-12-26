// Package lambdaenv 提供兩個 Lambda 函式共用的啟動設定
package lambdaenv

import (
	"context"
	"fmt"
	"io"
	"log/slog"
	"strings"
	"time"
	"unicode"

	"github.com/aws/aws-lambda-go/lambdacontext"
)

// Require 讀取必要的環境變數；沒有值或含有空白時，回傳的錯誤列出全部有問題的名稱，不含任何內容
//
// 這些值都是名稱或識別碼，含有空白多半是複製錯誤，啟動時不擋下就會變成每個請求都失敗
func Require(getenv func(string) string, names ...string) (map[string]string, error) {
	values := make(map[string]string, len(names))
	var unusable []string
	for _, name := range names {
		value := getenv(name)
		if value == "" || strings.ContainsFunc(value, unicode.IsSpace) {
			unusable = append(unusable, name)
		}
		values[name] = value
	}
	if len(unusable) > 0 {
		return nil, fmt.Errorf("環境變數沒有值或含有空白：%s", strings.Join(unusable, "、"))
	}
	return values, nil
}

// Now 回傳目前的時間，不帶單調時鐘的讀數
//
// Lambda 閒置時程式是暫停的，單調時鐘可能不前進；用它計算保存期限，舊的 Key 會比規定的時間更久才換掉
func Now() time.Time { return time.Now().Round(0) }

// NewLogger 建立每筆一行 JSON 的 logger，欄位名稱符合 Lambda 的 JSON log 格式
//
// 執行期間的每一筆都帶有 Lambda 的 requestId，和平台自己的紀錄 (例如逾時) 相同
func NewLogger(w io.Writer) *slog.Logger {
	return slog.New(requestIDHandler{slog.NewJSONHandler(w, &slog.HandlerOptions{ReplaceAttr: lambdacontext.ReplaceAttr})})
}

// requestIDHandler 從 context 取出 Lambda 的 requestId；函式庫的同類型別只能寫到標準輸出，測試讀不到
type requestIDHandler struct {
	slog.Handler
}

func (h requestIDHandler) Handle(ctx context.Context, record slog.Record) error {
	if runtime, ok := lambdacontext.FromContext(ctx); ok {
		record = record.Clone()
		record.AddAttrs(slog.String("requestId", runtime.AwsRequestID))
	}
	return h.Handler.Handle(ctx, record)
}

func (h requestIDHandler) WithAttrs(attributes []slog.Attr) slog.Handler {
	return requestIDHandler{h.Handler.WithAttrs(attributes)}
}

func (h requestIDHandler) WithGroup(name string) slog.Handler {
	return requestIDHandler{h.Handler.WithGroup(name)}
}
