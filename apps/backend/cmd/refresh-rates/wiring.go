package main

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"time"

	"github.com/aws/aws-lambda-go/lambda/messages"
	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb"
	"github.com/aws/aws-sdk-go-v2/service/secretsmanager"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/lambdaenv"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/rates"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/secret"
)

// errAWSConfig 取代 SDK 的錯誤文字，它可能帶有本機路徑或帳號資訊
var errAWSConfig = errors.New("無法載入 AWS 設定")

// runInput 是執行時的輸入，排程不帶內容；Force 是 true 時不論資料是否到期都查詢供應商
type runInput struct {
	Force bool `json:"force"`
}

type runFunc func(ctx context.Context, input runInput) (rates.Report, error)

// newRun 讀取環境變數並組成一次執行的函式，設定不完整時回傳錯誤
func newRun(awsConfig aws.Config, endpoint string, getenv func(string) string, logger *slog.Logger, now func() time.Time) (runFunc, error) {
	environment, err := lambdaenv.Require(getenv, "RATES_TABLE", "EXCHANGE_RATE_SECRET_ID")
	if err != nil {
		return nil, err
	}
	refresher := rates.Refresher{
		Provider: rates.NewProvider(endpoint),
		Store:    rates.NewDynamoStore(dynamodb.NewFromConfig(awsConfig), environment["RATES_TABLE"]),
		Keys: keyReader{secret.NewReader(
			secretsmanager.NewFromConfig(awsConfig), environment["EXCHANGE_RATE_SECRET_ID"], logger, now)},
		Logger: logger,
		Now:    now,
	}
	return func(ctx context.Context, input runInput) (rates.Report, error) {
		report := refresher.Run(ctx, input.Force)
		if report.Failed() {
			return rates.Report{}, failedRun(report)
		}
		return report, nil
	}, nil
}

// failedRun 讓執行以失敗結束，錯誤訊息是報告的 JSON
//
// Lambda 失敗時只回傳錯誤，不回傳函式的結果，部署流程要靠它分辨是供應商暫時不能用還是 Key 有問題
func failedRun(report rates.Report) error {
	// 只有字串與布林值，編碼不會失敗
	encoded, _ := json.Marshal(report)
	return messages.InvokeResponse_Error{Message: string(encoded), Type: "RefreshFailed"}
}

// keyReader 讓更新流程讀取供應商的 Key
type keyReader struct {
	reader *secret.Reader
}

func (k keyReader) Key(ctx context.Context, fresh bool) (string, string, error) {
	read := k.reader.Get
	if fresh {
		read = k.reader.Refresh
	}
	value, err := read(ctx)
	return value.Key, value.VersionID, err
}
