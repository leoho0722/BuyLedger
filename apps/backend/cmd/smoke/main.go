// smoke 在每次部署之後檢查後端：拒絕沒有 token 的請求，測試環境另外走完四條路由
package main

import (
	"context"
	"fmt"
	"os"
	"time"
)

func main() {
	parsed, err := parseOptions(os.Args[1:], os.Getenv)
	if err == nil {
		check := smoke{
			options: parsed, exchangeEndpoint: appCheckEndpoint,
			output: os.Stdout, now: time.Now, sleep: time.Sleep,
		}
		err = check.run(context.Background())
	}
	if err != nil {
		fmt.Fprintln(os.Stdout, "失敗："+err.Error())
		os.Exit(1)
	}
}
