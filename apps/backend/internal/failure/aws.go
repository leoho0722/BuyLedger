package failure

import (
	"context"
	"errors"
	"net/http"
	"strings"

	"github.com/aws/aws-sdk-go-v2/aws/retry"
	"github.com/aws/smithy-go"
	smithyhttp "github.com/aws/smithy-go/transport/http"
)

// awsCategories 是需要分辨的 AWS 錯誤代碼；同一種錯誤在不同服務不一定有 Exception 字尾，所以比對時去掉
var awsCategories = map[string]string{
	"AccessDenied":                          "access-denied",
	"ResourceNotFound":                      "not-found",
	"OutboundWebIdentityFederationDisabled": "federation-disabled",
	"SessionDurationEscalation":             "session-too-short",
	"RegionalSignerUnavailable":             categoryCloudUnavailable,
}

// categoryCloudUnavailable 代表 AWS 暫時不能處理請求，不是我們的設定錯誤
const categoryCloudUnavailable = "cloud-unavailable"

// FromAWS 把 AWS SDK 的錯誤轉成分類；AWS 的錯誤代碼是固定的名稱，可以記錄，訊息則帶有資源名稱
func FromAWS(err error) *Error {
	var api smithy.APIError
	code := ""
	if errors.As(err, &api) {
		code = api.ErrorCode()
	}
	var response *smithyhttp.ResponseError
	_, throttled := retry.DefaultThrottleErrorCodes[code]
	switch known := awsCategories[strings.TrimSuffix(code, "Exception")]; {
	case known != "":
		return New(known, err)
	case throttled, errors.As(err, &response) && response.HTTPStatusCode() >= http.StatusInternalServerError:
		return New(categoryCloudUnavailable, err)
	case code != "":
		return New("aws-"+code, err)
	case errors.Is(err, context.DeadlineExceeded):
		return New("timeout", err)
	default:
		return New("unreachable", err)
	}
}
