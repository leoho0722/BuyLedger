package failure

import (
	"context"
	"errors"
	"net/http"
)

// FromConnection 分類沒有收到完整回應的失敗；原本的錯誤文字帶有網址
func FromConnection(err error) *Error {
	if errors.Is(err, context.DeadlineExceeded) {
		return New("timeout", err)
	}
	return New("unreachable", err)
}

// IsTemporary 判斷狀態碼是不是代表服務暫時不能處理請求，而不是拒絕了它的內容
func IsTemporary(status int) bool {
	return status == http.StatusRequestTimeout || status == http.StatusTooManyRequests || status >= http.StatusInternalServerError
}
