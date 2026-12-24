package failure

import (
	"context"
	"errors"

	"github.com/aws/smithy-go"
)

// FromAWS 把 AWS SDK 的錯誤轉成分類；AWS 的錯誤代碼是固定的名稱，可以記錄，訊息則帶有資源名稱
func FromAWS(err error) *Error {
	var api smithy.APIError
	switch {
	case errors.As(err, &api):
		switch api.ErrorCode() {
		case "AccessDeniedException":
			return New("access-denied", err)
		case "ResourceNotFoundException":
			return New("not-found", err)
		default:
			return New("aws-"+api.ErrorCode(), err)
		}
	case errors.Is(err, context.DeadlineExceeded):
		return New("timeout", err)
	default:
		return New("unreachable", err)
	}
}
