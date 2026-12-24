// Package appchecktest 提供本機的 App Check 公鑰端點與測試用的 token，不連到 Firebase
package appchecktest

import (
	"crypto/rand"
	"crypto/rsa"
	"encoding/base64"
	"encoding/json"
	"math/big"
	"net/http"
	"net/http/httptest"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"firebase.google.com/go/v4/appcheck"
	"github.com/golang-jwt/jwt/v4"
)

const (
	// ProjectID 是測試用的 Firebase 專案
	ProjectID = "example-project"
	// AppID 是測試用的 App
	AppID = "1:1234567890:ios:0123456789abcdef"
)

// Key 是簽 token 的金鑰
type Key struct {
	ID      string
	Private *rsa.PrivateKey
}

// NewKey 產生一把金鑰
func NewKey(t testing.TB, id string) Key {
	t.Helper()
	private, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatal(err)
	}
	return Key{id, private}
}

// Server 是公鑰端點，可以更換公鑰、停止回應，並計算下載次數
type Server struct {
	mu        sync.Mutex
	keys      []Key
	failing   bool
	downloads atomic.Int32
}

// New 啟動公鑰端點，並讓 SDK 在這個測試期間改從這裡下載；使用它的測試不可以平行執行
func New(t testing.TB, keys ...Key) *Server {
	t.Helper()
	s := &Server{keys: keys}
	endpoint := httptest.NewServer(s)
	original := appcheck.JWKSUrl
	appcheck.JWKSUrl = endpoint.URL
	t.Cleanup(func() {
		appcheck.JWKSUrl = original
		endpoint.Close()
	})
	return s
}

// SetKeys 更換公鑰並恢復回應
func (s *Server) SetKeys(keys ...Key) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.failing, s.keys = false, keys
}

// Fail 讓之後的下載都失敗
func (s *Server) Fail() {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.failing = true
}

// Downloads 回傳下載次數
func (s *Server) Downloads() int { return int(s.downloads.Load()) }

// ServeHTTP 回傳目前的公鑰
func (s *Server) ServeHTTP(w http.ResponseWriter, _ *http.Request) {
	s.downloads.Add(1)
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.failing {
		w.WriteHeader(http.StatusServiceUnavailable)
		return
	}
	var set struct {
		Keys []map[string]string `json:"keys"`
	}
	for _, key := range s.keys {
		encode := base64.RawURLEncoding.EncodeToString
		set.Keys = append(set.Keys, map[string]string{
			"kty": "RSA", "use": "sig", "alg": "RS256", "kid": key.ID,
			"n": encode(key.Private.N.Bytes()), "e": encode(big.NewInt(int64(key.Private.E)).Bytes()),
		})
	}
	_ = json.NewEncoder(w).Encode(set)
}

// Token 產生一個有效的 token；adjust 不是 nil 時先改動內容再簽章
func Token(t testing.TB, key Key, adjust func(claims jwt.MapClaims, header map[string]any)) string {
	t.Helper()
	claims := jwt.MapClaims{
		"iss": "https://firebaseappcheck.googleapis.com/1234567890",
		"aud": []string{"projects/1234567890", "projects/" + ProjectID},
		"sub": AppID,
		"iat": time.Now().Add(-time.Minute).Unix(),
		"exp": time.Now().Add(time.Hour).Unix(),
	}
	unsigned := jwt.NewWithClaims(jwt.SigningMethodRS256, claims)
	unsigned.Header["kid"] = key.ID
	if adjust != nil {
		adjust(claims, unsigned.Header)
	}
	signed, err := unsigned.SignedString(key.Private)
	if err != nil {
		t.Fatal(err)
	}
	return signed
}
