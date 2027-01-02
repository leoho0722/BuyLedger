package httpapi

import "net/http"

// apiError 是一種錯誤回應；message 是固定的句子，不放任何執行時的內容
type apiError struct {
	status  int
	code    string
	message string
}

var (
	errInvalidRequest = apiError{
		http.StatusBadRequest, "invalid_request", "The request body is missing a field or is malformed.",
	}
	errUnsupportedProvider = apiError{
		http.StatusBadRequest, "unsupported_provider", "This AI provider is not available.",
	}
	errAppCheckRequired = apiError{
		http.StatusUnauthorized, "app_check_required", "An App Check token is required.",
	}
	errAppCheckInvalid = apiError{
		http.StatusUnauthorized, "app_check_invalid", "The App Check token was rejected.",
	}
	errUnsupportedBase = apiError{
		http.StatusNotFound, "unsupported_base", "Exchange rates for this base currency are not available.",
	}
	errInternal = apiError{
		http.StatusInternalServerError, "internal", "The request could not be completed.",
	}
	errVerificationUnavailable = apiError{
		http.StatusServiceUnavailable, "verification_unavailable", "App Check tokens cannot be verified right now.",
	}
	errRatesUnavailable = apiError{
		http.StatusServiceUnavailable, "rates_unavailable", "No exchange rate data is available yet.",
	}
	errCredentialUnavailable = apiError{
		http.StatusServiceUnavailable, "credential_unavailable", "The credential is not available right now.",
	}
)

// allErrors 是契約 README 列出的全部錯誤代碼，測試以它比對文件
var allErrors = []apiError{
	errInvalidRequest, errUnsupportedProvider, errAppCheckRequired, errAppCheckInvalid, errUnsupportedBase,
	errInternal, errVerificationUnavailable, errRatesUnavailable, errCredentialUnavailable,
}
