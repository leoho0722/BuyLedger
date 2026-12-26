// api 是回應 App 請求的 Lambda 函式
package main

import (
	"context"
	"os"

	"github.com/aws/aws-lambda-go/lambda"
	"github.com/aws/aws-sdk-go-v2/config"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/accesstoken"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/aimodels"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/lambdaenv"
)

func main() {
	logger := lambdaenv.NewLogger(os.Stdout)
	// 啟動時的錯誤都由我們自己寫成，只含環境變數的名稱與選單的內容，可以整段記錄
	stop := func(err error) {
		logger.Error("startup failed", "reason", err.Error())
		os.Exit(1)
	}
	menu, err := aimodels.Load()
	if err != nil {
		stop(err)
	}
	awsConfig, err := config.LoadDefaultConfig(context.Background())
	if err != nil {
		stop(errAWSConfig)
	}
	function, err := newFunction(awsConfig, accesstoken.DefaultEndpoint, menu, os.Getenv, logger, lambdaenv.Now)
	if err != nil {
		stop(err)
	}
	lambda.Start(function.Handle)
}
