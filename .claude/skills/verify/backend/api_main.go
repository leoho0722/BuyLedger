// 本機驗證用的進入點：建置時取代 cmd/api/main.go，組裝的程式和 Lambda 相同，AWS、Anthropic、Firebase 與匯率服務是替身
//
// 由 ../scripts/backend.sh 以 go build -overlay 編譯；替身沿用 internal/ 內測試使用的假端點
package main

import (
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"log"
	"maps"
	"net"
	"net/http"
	"os"
	"regexp"
	"slices"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/aws/aws-lambda-go/events"
	"github.com/aws/aws-lambda-go/lambda"
	"github.com/aws/aws-lambda-go/lambdacontext"
	"github.com/golang-jwt/jwt/v4"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/aimodels"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/appchecktest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/awstest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/httpapi"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/lambdaenv"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/providertest"
)

const (
	table    = "example-table"
	secretID = "example-rates-secret"
	ratesKey = "example-rates-key"
)

// process 讓只接受 testing.TB 的假端點在一般程式使用；沒有覆寫的方法不會被呼叫
type process struct{ testing.TB }

func (process) Helper()                           {}
func (process) Cleanup(func())                    {}
func (process) Fatal(values ...any)               { log.Fatal(values...) }
func (process) Fatalf(format string, args ...any) { log.Fatalf(format, args...) }

// state 是其他指令需要的網址，寫進狀態檔
type state struct {
	API        string `json:"api"`
	Control    string `json:"control"`
	AWS        string `json:"aws"`
	AIProvider string `json:"aiProvider"`
	Table      string `json:"table"`
	SecretID   string `json:"secretId"`
}

// doubles 是全部的替身
type doubles struct {
	aws        *awstest.Server
	ai         *providertest.Server
	appCheck   *appchecktest.Server
	key, other appchecktest.Key
	// ratesFault 是匯率服務的失敗，空字串代表正常
	ratesFault atomic.Value
}

func main() {
	statePath := flag.String("state", "", "寫入網址的檔案")
	flag.Parse()
	if err := serve(*statePath); err != nil {
		log.Fatal(err)
	}
}

func serve(statePath string) error {
	d := &doubles{
		aws: awstest.New(process{}), ai: providertest.New(process{}),
		key: appchecktest.NewKey(process{}, "verify"), other: appchecktest.NewKey(process{}, "verify"),
	}
	d.ratesFault.Store("")
	d.appCheck = appchecktest.New(process{}, d.key)
	d.aws.SetSecret(secretID, awstest.Secret{Value: ratesKey, VersionID: "example-version"})

	menu, err := aimodels.Load()
	if err != nil {
		return err
	}
	environment := map[string]string{
		"RATES_TABLE":                  table,
		"ANTHROPIC_FEDERATION_RULE_ID": providertest.RuleID,
		"ANTHROPIC_ORGANIZATION_ID":    providertest.OrganizationID,
		"FIREBASE_PROJECT_ID":          appchecktest.ProjectID,
		"FIREBASE_APP_IDS":             appchecktest.AppID,
	}
	getenv := func(name string) string { return environment[name] }
	function, err := newFunction(d.aws.Config(), d.ai.URL, menu, getenv, lambdaenv.NewLogger(os.Stdout), lambdaenv.Now)
	if err != nil {
		return err
	}

	// 只接受本機的連線，連接埠由系統分配，不會和其他工作衝突
	api, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return err
	}
	control, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return err
	}
	encoded, err := json.Marshal(state{
		API: "http://" + api.Addr().String(), Control: "http://" + control.Addr().String(),
		AWS: d.aws.URL, AIProvider: d.ai.URL, Table: table, SecretID: secretID,
	})
	if err != nil {
		return err
	}
	if err := os.WriteFile(statePath, encoded, 0o600); err != nil {
		return err
	}
	failed := make(chan error, 2)
	go func() { failed <- http.Serve(api, gateway(lambda.NewHandler(function.Handle))) }()
	go func() { failed <- http.Serve(control, d.controls()) }()
	return <-failed
}

// gateway 代替 API Gateway：比對路由，轉成 payload 格式 2.0 的事件再交給函式；不模擬速率限制
func gateway(function lambda.Handler) http.Handler {
	mux := http.NewServeMux()
	parameter := regexp.MustCompile(`\{(\w+)\}`)
	var requests atomic.Int64
	for _, key := range httpapi.RouteKeys() {
		mux.HandleFunc(key, func(w http.ResponseWriter, r *http.Request) {
			body, err := io.ReadAll(r.Body)
			if err != nil {
				return
			}
			parameters := map[string]string{}
			for _, match := range parameter.FindAllStringSubmatch(key, -1) {
				parameters[match[1]] = r.PathValue(match[1])
			}
			headers := map[string]string{}
			for name, values := range r.Header {
				headers[strings.ToLower(name)] = strings.Join(values, ",")
			}
			id := fmt.Sprintf("verify-%d", requests.Add(1))
			event, err := json.Marshal(events.APIGatewayV2HTTPRequest{
				Version: "2.0", RouteKey: key, RawPath: r.URL.Path, RawQueryString: r.URL.RawQuery,
				Headers: headers, PathParameters: parameters, Body: string(body),
				RequestContext: events.APIGatewayV2HTTPRequestContext{RequestID: id, RouteKey: key},
			})
			if err != nil {
				http.Error(w, err.Error(), http.StatusInternalServerError)
				return
			}
			ctx := lambdacontext.NewContext(r.Context(), &lambdacontext.LambdaContext{AwsRequestID: id})
			output, err := function.Invoke(ctx, event)
			var response events.APIGatewayV2HTTPResponse
			if err != nil || json.Unmarshal(output, &response) != nil {
				reply(w, http.StatusInternalServerError, `{"message":"Internal Server Error"}`)
				return
			}
			for name, value := range response.Headers {
				w.Header().Set(name, value)
			}
			w.Header().Set("Apigw-Requestid", id)
			w.WriteHeader(response.StatusCode)
			_, _ = io.WriteString(w, response.Body)
		})
	}
	mux.HandleFunc("/", func(w http.ResponseWriter, _ *http.Request) {
		reply(w, http.StatusNotFound, `{"message":"Not Found"}`)
	})
	return mux
}

func reply(w http.ResponseWriter, status int, body string) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_, _ = io.WriteString(w, body)
}

// faults 是可以切換的失敗，每次只有一種，先恢復正常再套用
var faults = map[string]func(*doubles){
	"none":            func(*doubles) {},
	"database":        func(d *doubles) { d.aws.Fail("InternalServerError", "GetItem", "PutItem") },
	"identity":        func(d *doubles) { d.aws.FailIdentityToken(http.StatusForbidden, "AccessDenied") },
	"ai-provider":     func(d *doubles) { d.ai.AnswerExchange(providertest.Response{Status: 503, Body: "{}"}) },
	"app-check-keys":  func(d *doubles) { d.appCheck.Fail() },
	"rates-down":      func(d *doubles) { d.ratesFault.Store("down") },
	"rates-quota":     func(d *doubles) { d.ratesFault.Store("quota-reached") },
	"rates-malformed": func(d *doubles) { d.ratesFault.Store("malformed") },
}

func (d *doubles) clear() {
	d.aws.Fail("")
	d.aws.FailIdentityToken(0, "")
	d.ai.AnswerExchange(providertest.Response{})
	d.appCheck.SetKeys(d.key)
	d.ratesFault.Store("")
}

// token 產生一種 App Check token
func (d *doubles) token(kind string) (string, error) {
	change := func(adjust func(jwt.MapClaims)) string {
		return appchecktest.Token(process{}, d.key, func(claims jwt.MapClaims, _ map[string]any) { adjust(claims) })
	}
	switch kind {
	case "valid":
		return appchecktest.Token(process{}, d.key, nil), nil
	case "expired":
		return change(func(claims jwt.MapClaims) { claims["exp"] = time.Now().Add(-time.Hour).Unix() }), nil
	case "other-app":
		return change(func(claims jwt.MapClaims) { claims["sub"] = "1:1234567890:ios:ffffffffffffffff" }), nil
	case "other-project":
		return change(func(claims jwt.MapClaims) {
			claims["aud"] = []string{"projects/999", "projects/other-project"}
			claims["iss"] = "https://firebaseappcheck.googleapis.com/999"
		}), nil
	case "forged":
		return appchecktest.Token(process{}, d.other, nil), nil
	}
	return "", errors.New("token 的種類：valid、expired、other-app、other-project、forged")
}

// controls 是驗證流程使用的操作，和 API 分開，不會影響 API 的路由
func (d *doubles) controls() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /token/{kind}", func(w http.ResponseWriter, r *http.Request) {
		token, err := d.token(r.PathValue("kind"))
		if err != nil {
			http.Error(w, err.Error(), http.StatusBadRequest)
			return
		}
		_, _ = io.WriteString(w, token)
	})
	mux.HandleFunc("POST /fault/{name}", func(w http.ResponseWriter, r *http.Request) {
		apply, known := faults[r.PathValue("name")]
		if !known {
			http.Error(w, "失敗的種類："+strings.Join(slices.Sorted(maps.Keys(faults)), "、"), http.StatusBadRequest)
			return
		}
		d.clear()
		apply(d)
		fmt.Fprintln(w, "替身目前的失敗："+r.PathValue("name"))
	})
	// 部署後的冒煙測試以 debug token 換取 App Check token 的服務
	mux.HandleFunc("POST /v1/projects/{project}/apps/{app}", func(w http.ResponseWriter, _ *http.Request) {
		token, _ := d.token("valid")
		_ = json.NewEncoder(w).Encode(map[string]string{"token": token})
	})
	mux.HandleFunc("GET /rates/{operation...}", d.serveRates)
	return mux
}

// serveRates 代替匯率服務，只接受替身的 Key
func (d *doubles) serveRates(w http.ResponseWriter, r *http.Request) {
	fault := d.ratesFault.Load().(string)
	now := time.Now().Unix()
	switch {
	case fault == "down":
		reply(w, http.StatusServiceUnavailable, "{}")
	case fault == "malformed":
		reply(w, http.StatusOK, `{"result":"success"}`)
	case fault != "":
		reply(w, http.StatusOK, `{"result":"error","error-type":"`+fault+`"}`)
	case r.Header.Get("Authorization") != "Bearer "+ratesKey:
		reply(w, http.StatusForbidden, `{"result":"error","error-type":"invalid-key"}`)
	case r.PathValue("operation") == "codes":
		reply(w, http.StatusOK, `{"result":"success","supported_codes":[["USD","United States Dollar"],`+
			`["TWD","New Taiwan Dollar"],["JPY","Japanese Yen"],["KRW","South Korean Won"]]}`)
	default:
		// XXX 是 0，後端應該略過它
		reply(w, http.StatusOK, fmt.Sprintf(`{"result":"success","time_last_update_unix":%d,"time_next_update_unix":%d,`+
			`"base_code":"TWD","conversion_rates":{"TWD":1,"USD":0.03174,"JPY":4.7123,"KRW":44.0500,"XXX":0}}`, now-3600, now+82800))
	}
}
