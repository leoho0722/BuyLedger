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
	"github.com/aws/aws-sdk-go-v2/service/sts"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/accesstoken"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/aimodels"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/appcheck"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/credential"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/httpapi"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/lambdaenv"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/providerprobe"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/rates"
)

// errAWSConfig 取代 SDK 的錯誤文字，它可能帶有本機路徑或帳號資訊
var errAWSConfig = errors.New("無法載入 AWS 設定")

// newFunction 讀取環境變數並組成 Lambda 的進入點，設定不完整時回傳錯誤；aiEndpoint 是 AI 供應商的網址
func newFunction(awsConfig aws.Config, aiEndpoint string, menu aimodels.Menu, getenv func(string) string, logger *slog.Logger, now func() time.Time) (*function, error) {
	environment, err := lambdaenv.Require(getenv,
		"RATES_TABLE", "ANTHROPIC_FEDERATION_RULE_ID", "ANTHROPIC_ORGANIZATION_ID", "FIREBASE_PROJECT_ID", "FIREBASE_APP_IDS")
	if err != nil {
		return nil, err
	}
	appIDs := strings.Split(environment["FIREBASE_APP_IDS"], ",")
	verifier, err := appcheck.New(environment["FIREBASE_PROJECT_ID"], appIDs, logger, now)
	if err != nil {
		return nil, fmt.Errorf("FIREBASE_PROJECT_ID 或 FIREBASE_APP_IDS 不能使用：%w", err)
	}
	exchanger := accesstoken.NewExchanger(sts.NewFromConfig(awsConfig), aiEndpoint, accesstoken.Rule{
		ID: environment["ANTHROPIC_FEDERATION_RULE_ID"], OrganizationID: environment["ANTHROPIC_ORGANIZATION_ID"],
	}, now)
	credentials := providerCredentials{"anthropic": accesstoken.NewKeeper(exchanger, logger, now)}
	for _, provider := range menu.Providers {
		if credentials[provider.ID] == nil {
			return nil, fmt.Errorf("模型選單的供應商 %s 沒有設定憑證的來源", provider.ID)
		}
	}
	app, err := httpapi.New(httpapi.Dependencies{
		Verifier:    appVerifier{verifier},
		Rates:       storedRates{rates.NewDynamoStore(dynamodb.NewFromConfig(awsConfig), environment["RATES_TABLE"])},
		Bases:       rates.BaseCurrencies,
		Models:      modelsForApp(menu),
		Credentials: credentials,
		NewSealer:   newSealer,
		Logger:      logger,
		Now:         now,
	})
	if err != nil {
		return nil, err
	}
	return &function{app: app, check: credentialCheck{
		exchange: exchanger.Exchange, confirm: providerprobe.New(aiEndpoint).Confirm, logger: logger, now: now,
	}}, nil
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

// providerCredentials 是各供應商的憑證來源
type providerCredentials map[string]*accesstoken.Keeper

func (c providerCredentials) Credential(ctx context.Context, provider string) (httpapi.Credential, error) {
	keeper := c[provider]
	if keeper == nil {
		return httpapi.Credential{}, failure.New("unknown-provider", nil)
	}
	token, err := keeper.Token(ctx)
	return httpapi.Credential{AccessToken: token.Value, ExpiresAt: token.ExpiresAt}, err
}

func newSealer(publicKey []byte) (httpapi.Sealer, error) {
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
