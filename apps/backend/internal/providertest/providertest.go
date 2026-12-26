// Package providertest 提供本機的假 AI 供應商端點，讓測試檢查實際送出的請求，不連到供應商
package providertest

import (
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
)

const (
	// RuleID 與 OrganizationID 是測試用的識別碼，不是真的
	RuleID         = "example-federation-rule"
	OrganizationID = "example-organization"
)

// Request 是端點收到的一個請求
type Request struct {
	Method string
	Path   string
	Header http.Header
	Body   []byte
}

// Response 是換取 token 的回應；Status 是 0 時回傳正常的內容
type Response struct {
	Status int
	Body   string
}

// Server 是假端點：每次換發不同的 token，只接受上面的識別碼，同一張 JWT 只接受一次
type Server struct {
	URL string

	mu           sync.Mutex
	requests     []Request
	assertions   map[string]bool
	tokens       map[string]bool
	exchange     Response
	modelsStatus int
	beforeAnswer func()
	hang         chan struct{}
}

// New 啟動假端點，測試結束時關閉
func New(t testing.TB) *Server {
	t.Helper()
	s := &Server{assertions: map[string]bool{}, tokens: map[string]bool{}}
	server := httptest.NewServer(s)
	s.URL = server.URL
	t.Cleanup(func() {
		s.Hang(false)
		server.Close()
	})
	return s
}

// AccessToken 是第 n 次換發的假 token，從 1 開始
func AccessToken(n int) string { return fmt.Sprintf("example-access-token-%d", n) }

// TokenBody 組成換發成功的回應，changes 改掉其中的欄位，值是 nil 時移除
func TokenBody(token string, changes map[string]any) string {
	fields := map[string]any{
		"access_token": token, "token_type": "Bearer", "expires_in": 3600, "scope": "workspace:inference",
	}
	for name, value := range changes {
		if value == nil {
			delete(fields, name)
		} else {
			fields[name] = value
		}
	}
	body, _ := json.Marshal(fields)
	return string(body)
}

// AnswerExchange 指定之後換發的回應，Response{} 代表恢復正常
func (s *Server) AnswerExchange(response Response) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.exchange = response
}

// AnswerModels 指定之後讀取模型清單的狀態碼，0 代表恢復正常
func (s *Server) AnswerModels(status int) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.modelsStatus = status
}

// BeforeAnswer 在每次回應之前執行，用來推進測試的時鐘
func (s *Server) BeforeAnswer(action func()) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.beforeAnswer = action
}

// Hang 讓之後的請求都不回應，直到恢復或呼叫端放棄
func (s *Server) Hang(hanging bool) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.hang != nil {
		close(s.hang)
		s.hang = nil
	}
	if hanging {
		s.hang = make(chan struct{})
	}
}

// Requests 回傳送到一個路徑的請求
func (s *Server) Requests(path string) []Request {
	s.mu.Lock()
	defer s.mu.Unlock()
	var requests []Request
	for _, request := range s.requests {
		if request.Path == path {
			requests = append(requests, request)
		}
	}
	return requests
}

// Exchanges 回傳換取 token 的次數
func (s *Server) Exchanges() int { return len(s.Requests("/v1/oauth/token")) }

// ServeHTTP 處理一個請求
func (s *Server) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	body, _ := io.ReadAll(r.Body)
	s.mu.Lock()
	s.requests = append(s.requests, Request{r.Method, r.URL.Path, r.Header.Clone(), body})
	hang, before := s.hang, s.beforeAnswer
	s.mu.Unlock()
	if before != nil {
		before()
	}
	if hang != nil {
		select {
		case <-hang:
		case <-r.Context().Done():
		}
		return
	}

	s.mu.Lock()
	defer s.mu.Unlock()
	w.Header().Set("Content-Type", "application/json")
	switch r.Method + " " + r.URL.Path {
	case "POST /v1/oauth/token":
		s.answerExchange(w, body)
	case "GET /v1/models":
		token, bearer := strings.CutPrefix(r.Header.Get("Authorization"), "Bearer ")
		status := s.modelsStatus
		if status == 0 {
			status = http.StatusOK
			if !bearer || !s.tokens[token] || r.Header.Get("anthropic-version") == "" {
				status = http.StatusUnauthorized
			}
		}
		s.writeStatus(w, status)
		_, _ = io.WriteString(w, `{"data":[]}`)
	default:
		http.NotFound(w, r)
	}
}

// writeStatus 寫入狀態碼，轉址時指向另一個路徑，測試用它確認沒有跟隨
func (s *Server) writeStatus(w http.ResponseWriter, status int) {
	if status/100 == 3 {
		w.Header().Set("Location", s.URL+"/redirected")
	}
	w.WriteHeader(status)
}

func (s *Server) answerExchange(w http.ResponseWriter, body []byte) {
	var request struct {
		Assertion      string `json:"assertion"`
		RuleID         string `json:"federation_rule_id"`
		OrganizationID string `json:"organization_id"`
	}
	_ = json.Unmarshal(body, &request)
	reused := s.assertions[request.Assertion]
	s.assertions[request.Assertion] = true
	switch {
	case s.exchange.Status != 0:
		s.writeStatus(w, s.exchange.Status)
		_, _ = io.WriteString(w, s.exchange.Body)
	case request.Assertion == "" || reused || request.RuleID != RuleID || request.OrganizationID != OrganizationID:
		w.WriteHeader(http.StatusUnauthorized)
		_, _ = io.WriteString(w, ErrorBody)
	default:
		token := AccessToken(len(s.tokens) + 1)
		s.tokens[token] = true
		_, _ = io.WriteString(w, TokenBody(token, nil))
	}
}

// ErrorBody 是換發失敗的回應，帶有規則的識別碼，測試用它確認內容沒有寫進 log 或回應
const ErrorBody = `{"type":"error","error":{"type":"authentication_error","message":"Authentication failed for ` + RuleID + `"}}`
