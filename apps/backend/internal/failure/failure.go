// Package failure 提供可以寫進 log 的失敗分類
//
// 雲端服務的錯誤文字帶有帳號 ID 與資源名稱，所以對外只公開分類，原本的錯誤只能以 errors.Is 與 errors.As 判斷
package failure

import "errors"

// 服務暫時不能用的分類，這時不能判斷設定對不對
const (
	CloudUnavailable    = "cloud-unavailable"
	ExchangeUnavailable = "exchange-unavailable"
	ProviderUnavailable = "provider-unavailable"
	Timeout             = "timeout"
	Unreachable         = "unreachable"
)

// TemporaryCategories 是上面的每一種，部署時遇到它們只警告；scripts/check-ai-credential.sh 寫了同一份
var TemporaryCategories = []string{CloudUnavailable, ExchangeUnavailable, ProviderUnavailable, Timeout, Unreachable}

// ShortLifetime 代表換到的 token 有效時間太短，要修正規則的期限
const ShortLifetime = "short-lifetime"

// Error 是帶有分類的失敗
type Error struct {
	category string
	cause    error
}

// New 建立帶有分類的失敗，cause 是原本的錯誤，可以是 nil
func New(category string, cause error) *Error {
	return &Error{category: category, cause: cause}
}

// Error 只回傳分類，不含原本的錯誤文字
func (e *Error) Error() string { return e.category }

// Category 回傳分類
func (e *Error) Category() string { return e.category }

// Unwrap 回傳原本的錯誤
func (e *Error) Unwrap() error { return e.cause }

// CategoryOf 取出錯誤的分類；沒有分類的錯誤回傳 unknown，它的文字可能帶有資源名稱
func CategoryOf(err error) string {
	var known *Error
	if errors.As(err, &known) {
		return known.Category()
	}
	return "unknown"
}
