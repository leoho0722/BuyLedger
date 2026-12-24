// refresh-rates 是定時更新匯率與幣別清單的 Lambda 函式
package main

import (
	"context"
	"os"

	"github.com/aws/aws-lambda-go/lambda"
	"github.com/aws/aws-sdk-go-v2/config"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/lambdaenv"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/rates"
)

func main() {
	logger := lambdaenv.NewLogger(os.Stdout)
	// 啟動時的錯誤都由我們自己寫成，只含環境變數的名稱與選單的內容，可以整段記錄
	stop := func(err error) {
		logger.Error("startup failed", "reason", err.Error())
		os.Exit(1)
	}
	awsConfig, err := config.LoadDefaultConfig(context.Background())
	if err != nil {
		stop(errAWSConfig)
	}
	run, err := newRun(awsConfig, rates.DefaultEndpoint, os.Getenv, logger, lambdaenv.Now)
	if err != nil {
		stop(err)
	}
	lambda.Start(run)
}
