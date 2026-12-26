package main

import (
	"context"
	"encoding/json"
	"errors"

	"github.com/aws/aws-lambda-go/events"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/httpapi"
)

// errMalformedEvent 取代 JSON 的錯誤文字，它可能帶有內容的片段
var errMalformedEvent = errors.New("事件的格式不對")

// function 是 Lambda 呼叫的進入點，分辨 App 的請求與部署流程的檢查
type function struct {
	app   *httpapi.Handler
	check credentialCheck
}

// Handle 處理一個事件；App 的請求失敗時也有回應，只有讀不懂事件時才回傳錯誤
func (f *function) Handle(ctx context.Context, event json.RawMessage) (any, error) {
	if isCredentialCheck(event) {
		return f.check.run(ctx), nil
	}
	var request events.APIGatewayV2HTTPRequest
	if json.Unmarshal(event, &request) != nil {
		return nil, errMalformedEvent
	}
	return f.app.Handle(ctx, request)
}

// isCredentialCheck 判斷事件是不是部署流程的檢查
//
// API Gateway 送來的事件一定有 routeKey 與 requestContext，App 不能決定最外層的欄位；有其中一個就當成 App 的請求
func isCredentialCheck(event json.RawMessage) bool {
	var fields struct {
		Check          string          `json:"check"`
		RouteKey       json.RawMessage `json:"routeKey"`
		RequestContext json.RawMessage `json:"requestContext"`
	}
	return json.Unmarshal(event, &fields) == nil && fields.Check == credentialCheckName &&
		fields.RouteKey == nil && fields.RequestContext == nil
}
