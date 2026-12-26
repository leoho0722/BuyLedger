package secret

import (
	"context"
	"encoding/json"
	"errors"
	"os"
	"strings"
	"testing"
	"time"

	"github.com/aws/aws-sdk-go-v2/service/secretsmanager"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/awstest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
)

const secretID = "example/secret"

var stored = Value{Key: "example-key", VersionID: "version-1"}

func newReader(t *testing.T, value Value) (*Reader, *awstest.Server) {
	t.Helper()
	server := awstest.New(t)
	server.SetSecret(secretID, awstest.Secret{Value: value.Key, VersionID: value.VersionID})
	return NewReader(secretsmanager.NewFromConfig(server.Config()), secretID), server
}

func requireCategory(t *testing.T, reader *Reader, category string) {
	t.Helper()
	value, err := reader.Read(context.Background())
	var known *failure.Error
	if value != (Value{}) || !errors.As(err, &known) || known.Category() != category || strings.Contains(err.Error(), "arn:aws") {
		t.Fatalf("得到 %+v %v，分類應為 %s", value, err, category)
	}
}

func TestReadsConfiguredSecret(t *testing.T) {
	reader, server := newReader(t, stored)
	if value, err := reader.Read(context.Background()); err != nil || value != stored {
		t.Fatalf("得到 %+v %v，應為 %+v", value, err, stored)
	}
	if calls := server.Calls("GetSecretValue"); len(calls) != 1 || calls[0].Input["SecretId"] != secretID {
		t.Fatalf("送出的請求不對：%v", calls)
	}
}

func TestFailedReadIsCategorized(t *testing.T) {
	reader, server := newReader(t, stored)
	server.Fail("AccessDeniedException")
	requireCategory(t, reader, "access-denied")

	reader, server = newReader(t, stored)
	server.Hang(true)
	reader.timeout = 50 * time.Millisecond
	requireCategory(t, reader, "timeout")

	reader, _ = newReader(t, stored)
	reader.secretID = "example/other"
	requireCategory(t, reader, "not-found")
}

func TestReadTimeoutIsFiveSeconds(t *testing.T) {
	if reader, _ := newReader(t, stored); reader.timeout != 5*time.Second {
		t.Fatalf("時限是 %v", reader.timeout)
	}
}

// 複製錯誤的 Key 在這裡擋下，不送給供應商
func TestMalformedKeyIsAFailedRead(t *testing.T) {
	// 部署腳本寫入前以同一組案例檢查，兩邊的規則才不會不同
	data, err := os.ReadFile("testdata/key-cases.json")
	if err != nil {
		t.Fatal(err)
	}
	type keyCase struct {
		Name   string `json:"name"`
		Key    string `json:"key"`
		Usable bool   `json:"usable"`
	}
	var cases []keyCase
	if err := json.Unmarshal(data, &cases); err != nil || len(cases) == 0 {
		t.Fatalf("讀不到案例：%v", err)
	}
	cases = append(cases, keyCase{"空字元", "example\x00key", false}) // 環境變數放不進空字元，只有這裡測得到
	for _, test := range cases {
		t.Run(test.Name, func(t *testing.T) {
			value := Value{test.Key, "version-2"}
			reader, _ := newReader(t, value)
			if !test.Usable {
				requireCategory(t, reader, "malformed-secret")
				return
			}
			if got, err := reader.Read(context.Background()); err != nil || got != value {
				t.Fatalf("得到 %+v %v，應為 %+v", got, err, value)
			}
		})
	}
}
