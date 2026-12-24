package main

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"strings"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb"
	"github.com/aws/aws-sdk-go-v2/service/secretsmanager"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/aimodels"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/appcheck"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/credential"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/httpapi"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/lambdaenv"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/rates"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/secret"
)

// errAWSConfig 取代 SDK 的錯誤文字，它可能帶有本機路徑或帳號資訊
var errAWSConfig = errors.New("無法載入 AWS 設定")

// newHandler 讀取環境變數並組成處理請求的 Handler，設定不完整時回傳錯誤
func newHandler(awsConfig aws.Config, menu aimodels.Menu, getenv func(string) string, logger *slog.Logger, now func() time.Time) (*httpapi.Handler, error) {
	environment, err := lambdaenv.Require(getenv, "RATES_TABLE", "ANTHROPIC_SECRET_ID", "FIREBASE_PROJECT_ID", "FIREBASE_APP_IDS")
	if err != nil {
		return nil, err
	}
	appIDs := strings.Split(environment["FIREBASE_APP_IDS"], ",")
	verifier, err := appcheck.New(environment["FIREBASE_PROJECT_ID"], appIDs, logger, now)
	if err != nil {
		return nil, fmt.Errorf("FIREBASE_PROJECT_ID 或 FIREBASE_APP_IDS 不能使用：%w", err)
	}
	secrets := secretsmanager.NewFromConfig(awsConfig)
	keys := providerKeys{
		"anthropic": secret.NewReader(secrets, environment["ANTHROPIC_SECRET_ID"], logger, now),
	}
	for _, provider := range menu.Providers {
		if keys[provider.ID] == nil {
			return nil, fmt.Errorf("模型選單的供應商 %s 沒有設定 Key 的來源", provider.ID)
		}
	}
	return httpapi.New(httpapi.Dependencies{
		Verifier:  appVerifier{verifier},
		Rates:     storedRates{rates.NewDynamoStore(dynamodb.NewFromConfig(awsConfig), environment["RATES_TABLE"])},
		Bases:     rates.BaseCurrencies,
		Models:    modelsForApp(menu),
		Keys:      keys,
		NewSealer: newSealer,
		Logger:    logger,
		Now:       now,
	})
}

// appVerifier 讓處理函式驗證 App Check token
type appVerifier struct {
	verifier *appcheck.Verifier
}

func (v appVerifier) Verify(ctx context.Context, token string) (httpapi.Verification, error) {
	result, err := v.verifier.Verify(ctx, token)
	return httpapi.Verification(result), err
}

// storedRates 讓處理函式讀取資料表內的匯率與幣別清單
type storedRates struct {
	store *rates.DynamoStore
}

func (s storedRates) ExchangeRates(ctx context.Context, base string) (httpapi.ExchangeRates, bool, error) {
	stored, exists, err := s.store.LoadRates(ctx, base)
	return httpapi.ExchangeRates(stored), exists, err
}

func (s storedRates) Currencies(ctx context.Context) (httpapi.Currencies, bool, error) {
	stored, exists, err := s.store.LoadCurrencies(ctx)
	return httpapi.Currencies(stored), exists, err
}

// providerKeys 是各供應商的 Key 來源
type providerKeys map[string]*secret.Reader

func (k providerKeys) ProviderKey(ctx context.Context, provider string) (string, error) {
	reader := k[provider]
	if reader == nil {
		return "", failure.New("unknown-provider", nil)
	}
	value, err := reader.Get(ctx)
	return value.Key, err
}

func newSealer(publicKey []byte) (httpapi.KeySealer, error) {
	recipient, err := credential.ParseRecipient(publicKey)
	if err != nil {
		return nil, err // 不直接回傳 recipient：內容是 nil 的指標放進介面後不等於 nil
	}
	return recipient, nil
}

func modelsForApp(menu aimodels.Menu) httpapi.AIModels {
	providers := make([]httpapi.AIProvider, 0, len(menu.Providers))
	for _, provider := range menu.Providers {
		models := make([]httpapi.AIModel, 0, len(provider.Models))
		for _, model := range provider.Models {
			models = append(models, httpapi.AIModel(model))
		}
		providers = append(providers, httpapi.AIProvider{ID: provider.ID, DefaultModel: provider.DefaultModel, Models: models})
	}
	return httpapi.AIModels{Providers: providers}
}
