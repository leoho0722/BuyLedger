// smoke 在每次部署之後檢查後端：拒絕沒有 token 的請求，測試環境另外走完四條路由
package main

import (
	"context"
	"errors"
	"fmt"
	"io"
	"os"
	"time"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/providerprobe"
)

func main() {
	if err := run(); err != nil {
		fmt.Fprintln(os.Stdout, "失敗："+err.Error())
		os.Exit(1)
	}
}

func run() error {
	parsed, err := parseOptions(os.Args[1:], os.Getenv)
	if err != nil {
		return err
	}
	summary := io.Discard
	// 只有在 GitHub Actions 執行時才有 job 摘要
	if path := os.Getenv("GITHUB_STEP_SUMMARY"); path != "" {
		file, err := os.OpenFile(path, os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0o644)
		if err != nil {
			return errors.New("無法寫入 job 摘要")
		}
		defer file.Close()
		summary = file
	}
	check := smoke{
		options: parsed, exchangeEndpoint: appCheckEndpoint, confirm: providerprobe.New(providerEndpoint).Confirm,
		output: os.Stdout, summary: summary, sleep: time.Sleep,
	}
	return check.run(context.Background())
}
