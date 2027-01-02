// 本機驗證用的進入點：建置時取代 cmd/smoke/main.go，以部署後的檢查走完四條路由，App Check 與 Anthropic 是替身
package main

import (
	"context"
	"fmt"
	"io"
	"os"
	"strings"
	"time"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/providerprobe"
)

func main() {
	if err := run(); err != nil {
		fmt.Println("失敗：" + err.Error())
		os.Exit(1)
	}
}

func run() error {
	control, aiProvider := os.Getenv("VERIFY_CONTROL"), os.Getenv("VERIFY_AI_PROVIDER")
	for _, address := range []string{control, aiProvider, os.Getenv("SMOKE_BASE_URL")} {
		if !strings.HasPrefix(address, "http://127.0.0.1:") {
			return fmt.Errorf("只能連到本機的替身，請以 backend.sh smoke 執行")
		}
	}
	parsed, err := parseOptions([]string{"-authenticated"}, os.Getenv)
	if err != nil {
		return err
	}
	check := smoke{
		options: parsed, exchangeEndpoint: control, confirm: providerprobe.New(aiProvider).Confirm,
		output: os.Stdout, summary: io.Discard, sleep: time.Sleep,
	}
	return check.run(context.Background())
}
