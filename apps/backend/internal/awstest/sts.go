package awstest

import (
	"fmt"
	"io"
	"net/http"
	"net/url"
)

// identityFailure 是 STS 的錯誤回應；body 有值時原樣回傳，模擬不是 AWS 格式的回應
type identityFailure struct {
	status int
	code   string
	body   string
}

// IdentityToken 是第 n 次簽發的假 JWT，從 1 開始
func IdentityToken(n int) string { return fmt.Sprintf("example-identity-token-%d", n) }

// FailIdentityToken 讓之後的 GetWebIdentityToken 都回傳指定的錯誤，其他服務不受影響；空字串代表恢復正常
func (s *Server) FailIdentityToken(status int, code string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.identityFailure = nil
	if code != "" {
		s.identityFailure = &identityFailure{status: status, code: code}
	}
}

// BreakIdentityToken 讓之後的 GetWebIdentityToken 都回傳不是 AWS 格式的內容
func (s *Server) BreakIdentityToken(status int, body string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.identityFailure = &identityFailure{status: status, body: body}
}

// queryInput 解析 Query 協定的請求，清單的每一項各是一個欄位，例如 Audience.member.1
func queryInput(body string) (string, map[string]any) {
	values, _ := url.ParseQuery(body)
	input := map[string]any{}
	for name := range values {
		if name != "Action" && name != "Version" {
			input[name] = values.Get(name)
		}
	}
	return values.Get("Action"), input
}

// serveQuery 以 STS 的 XML 格式回應
func (s *Server) serveQuery(w http.ResponseWriter, operation, failure string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	w.Header().Set("Content-Type", "text/xml")
	switch {
	case failure != "":
		failQuery(w, http.StatusBadRequest, failure)
	case operation != "GetWebIdentityToken":
		failQuery(w, http.StatusBadRequest, "InvalidAction")
	case s.identityFailure != nil && s.identityFailure.body != "":
		w.WriteHeader(s.identityFailure.status)
		_, _ = io.WriteString(w, s.identityFailure.body)
	case s.identityFailure != nil:
		failQuery(w, s.identityFailure.status, s.identityFailure.code)
	default:
		s.identityTokens++
		fmt.Fprintf(w, `<GetWebIdentityTokenResponse xmlns="https://sts.amazonaws.com/doc/2011-06-15/"><GetWebIdentityTokenResult>`+
			`<Expiration>2026-01-01T00:00:00Z</Expiration><WebIdentityToken>%s</WebIdentityToken>`+
			`</GetWebIdentityTokenResult></GetWebIdentityTokenResponse>`, IdentityToken(s.identityTokens))
	}
}

func failQuery(w http.ResponseWriter, status int, code string) {
	w.WriteHeader(status)
	fmt.Fprintf(w, `<ErrorResponse xmlns="https://sts.amazonaws.com/doc/2011-06-15/"><Error><Type>Sender</Type>`+
		`<Code>%s</Code><Message>not authorized on resource: %s</Message></Error><RequestId>example</RequestId></ErrorResponse>`,
		code, ResourceName)
}
