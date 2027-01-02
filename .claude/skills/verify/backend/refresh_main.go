// 本機驗證用的進入點：建置時取代 cmd/refresh-rates/main.go，執行一次匯率更新並印出結果
package main

import (
	"context"
	"errors"
	"flag"
	"fmt"
	"log"
	"os"
	"strings"

	"github.com/aws/aws-lambda-go/lambda"
	"github.com/aws/aws-lambda-go/lambda/messages"
	"github.com/aws/aws-sdk-go-v2/config"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/lambdaenv"
)

func main() {
	input := flag.String("input", "{}", "事件的內容，排程是 {}")
	flag.Parse()
	endpoint := os.Getenv("VERIFY_RATES_ENDPOINT")
	// 少了替身的網址時，SDK 會改連真的 AWS
	for _, address := range []string{endpoint, os.Getenv("AWS_ENDPOINT_URL")} {
		if !strings.HasPrefix(address, "http://127.0.0.1:") {
			log.Fatal("只能連到本機的替身，請以 backend.sh refresh 執行")
		}
	}
	awsConfig, err := config.LoadDefaultConfig(context.Background())
	if err != nil {
		log.Fatal(errAWSConfig)
	}
	run, err := newRun(awsConfig, endpoint, os.Getenv, lambdaenv.NewLogger(os.Stderr), lambdaenv.Now)
	if err != nil {
		log.Fatal(err)
	}
	output, err := lambda.NewHandler(run).Invoke(context.Background(), []byte(*input))
	if err != nil {
		message := err.Error()
		// 和部署流程相同，失敗時由 errorMessage 讀取每一項的結果
		if failed, ok := errors.AsType[messages.InvokeResponse_Error](err); ok {
			message = failed.Message
		}
		fmt.Println("執行失敗：" + message)
		os.Exit(1)
	}
	fmt.Println(string(output))
}
