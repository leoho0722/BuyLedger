// Package awstest 提供本機的假 AWS 端點，讓測試檢查 SDK 實際送出的請求，不連到 AWS
package awstest

import (
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"slices"
	"strings"
	"sync"
	"testing"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/credentials"
)

// Call 是端點收到的一次呼叫
type Call struct {
	Operation string
	Input     map[string]any
}

// Server 是假端點：DynamoDB 的資料放在記憶體，Secrets Manager 回傳設定的內容，STS 每次簽發不同的 JWT
type Server struct {
	URL string

	mu      sync.Mutex
	calls   []Call
	tables  map[string]map[string]json.RawMessage
	secrets map[string]Secret
	failure string
	failing []string
	hang    chan struct{}

	identityTokens  int
	identityFailure *identityFailure
}

// Secret 是一個 secret 目前的內容與版本
type Secret struct {
	Value     string
	VersionID string
}

// New 啟動假端點，測試結束時關閉
func New(t testing.TB) *Server {
	t.Helper()
	s := &Server{tables: map[string]map[string]json.RawMessage{}, secrets: map[string]Secret{}}
	server := httptest.NewServer(s)
	s.URL = server.URL
	t.Cleanup(func() {
		s.Hang(false)
		server.Close()
	})
	return s
}

// Config 回傳連到假端點的 SDK 設定，憑證是假的
func (s *Server) Config() aws.Config {
	return aws.Config{
		Region:       "ap-northeast-1",
		BaseEndpoint: aws.String(s.URL),
		Credentials:  credentials.NewStaticCredentialsProvider("example", "example", ""),
	}
}

// SetSecret 設定一個 secret 的內容
func (s *Server) SetSecret(id string, secret Secret) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.secrets[id] = secret
}

// Fail 讓之後的呼叫回傳指定的錯誤代碼，空字串代表恢復正常；列出操作時只有它們失敗，沒有列出時全部失敗
func (s *Server) Fail(code string, operations ...string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.failure, s.failing = code, operations
}

// Hang 讓之後的呼叫都不回應，直到恢復或呼叫端放棄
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

// Calls 回傳收到的呼叫，operation 是空字串時回傳全部
func (s *Server) Calls(operation string) []Call {
	s.mu.Lock()
	defer s.mu.Unlock()
	var calls []Call
	for _, call := range s.calls {
		if operation == "" || call.Operation == operation {
			calls = append(calls, call)
		}
	}
	return calls
}

// ServeHTTP 處理 SDK 的請求
func (s *Server) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	body, _ := io.ReadAll(r.Body)
	query := strings.HasPrefix(r.Header.Get("Content-Type"), "application/x-www-form-urlencoded")
	_, operation, _ := strings.Cut(r.Header.Get("X-Amz-Target"), ".")
	var input map[string]any
	if query {
		operation, input = queryInput(string(body))
	} else if err := json.Unmarshal(body, &input); err != nil {
		http.Error(w, "只支援 JSON 與 Query 協定："+r.Header.Get("Content-Type"), http.StatusBadRequest)
		return
	}

	s.mu.Lock()
	s.calls = append(s.calls, Call{operation, input})
	hang, failure := s.hang, s.failure
	if len(s.failing) > 0 && !slices.Contains(s.failing, operation) {
		failure = ""
	}
	s.mu.Unlock()
	if hang != nil {
		select {
		case <-hang:
		case <-r.Context().Done():
		}
		return
	}
	if query {
		s.serveQuery(w, operation, failure)
		return
	}
	w.Header().Set("Content-Type", "application/x-amz-json-1.0")
	if failure != "" {
		fail(w, failure)
		return
	}

	s.mu.Lock()
	defer s.mu.Unlock()
	switch operation {
	case "GetItem":
		item := s.tables[input["TableName"].(string)][itemID(input["Key"])]
		if item == nil {
			_, _ = io.WriteString(w, "{}")
			return
		}
		_ = json.NewEncoder(w).Encode(map[string]any{"Item": item})
	case "PutItem":
		table := input["TableName"].(string)
		if s.tables[table] == nil {
			s.tables[table] = map[string]json.RawMessage{}
		}
		item, _ := json.Marshal(input["Item"])
		s.tables[table][itemID(input["Item"])] = item
		_, _ = io.WriteString(w, "{}")
	case "GetSecretValue":
		secret, exists := s.secrets[input["SecretId"].(string)]
		if !exists {
			fail(w, "ResourceNotFoundException")
			return
		}
		_ = json.NewEncoder(w).Encode(map[string]any{"SecretString": secret.Value, "VersionId": secret.VersionID})
	default:
		fail(w, "UnknownOperationException")
	}
}

// itemID 取出分割鍵 id 的內容
func itemID(item any) string {
	key, _ := item.(map[string]any)["id"].(map[string]any)
	id, _ := key["S"].(string)
	return id
}

// fail 回傳 AWS 的錯誤格式；訊息和真的服務一樣帶有資源名稱
func fail(w http.ResponseWriter, code string) {
	w.WriteHeader(http.StatusBadRequest)
	_ = json.NewEncoder(w).Encode(map[string]string{
		"__type":  "com.amazonaws#" + code,
		"message": "not authorized on resource: " + ResourceName,
	})
}

// ResourceName 出現在每個錯誤訊息，測試用它確認 log 與回應沒有洩漏資源名稱
const ResourceName = "arn:aws:service:ap-northeast-1:000000000000:example-resource"
