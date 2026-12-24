// Package lambdaenv 提供兩個 Lambda 函式共用的啟動設定
package lambdaenv

import (
	"fmt"
	"io"
	"log/slog"
	"strings"

	"github.com/aws/aws-lambda-go/lambdacontext"
)

// Require 讀取必要的環境變數，缺少時回傳的錯誤列出全部缺少的名稱，不含任何內容
func Require(getenv func(string) string, names ...string) (map[string]string, error) {
	values := make(map[string]string, len(names))
	var missing []string
	for _, name := range names {
		value := getenv(name)
		if strings.TrimSpace(value) == "" {
			missing = append(missing, name)
		}
		values[name] = value
	}
	if len(missing) > 0 {
		return nil, fmt.Errorf("缺少環境變數：%s", strings.Join(missing, "、"))
	}
	return values, nil
}

// NewLogger 建立每筆一行 JSON 的 logger，欄位名稱符合 Lambda 的 JSON log 格式
func NewLogger(w io.Writer) *slog.Logger {
	return slog.New(slog.NewJSONHandler(w, &slog.HandlerOptions{ReplaceAttr: lambdacontext.ReplaceAttr}))
}
