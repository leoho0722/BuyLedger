package rates

import (
	"context"
	"errors"
	"reflect"
	"strings"
	"testing"
	"time"

	"github.com/aws/aws-sdk-go-v2/service/dynamodb"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb/types"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/awstest"
	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
)

var sampleRates = Rates{
	Base: "TWD", UpdatedAt: published, NextUpdateAt: nextPublish, Source: SourceName,
	Rates: map[string]string{"JPY": "4.7123", "KRW": "1262.0500"},
}

var sampleCurrencies = Currencies{UpdatedAt: currentTime, Codes: []string{"AED", "JPY"}}

func newDynamoStore(t *testing.T) (*awstest.Server, *DynamoStore) {
	server := awstest.New(t)
	return server, NewDynamoStore(dynamodb.NewFromConfig(server.Config()), "example-table")
}

func TestStoredDataIsReadBackUnchanged(t *testing.T) {
	_, store := newDynamoStore(t)
	ctx := context.Background()
	if err := errors.Join(store.SaveRates(ctx, sampleRates), store.SaveCurrencies(ctx, sampleCurrencies)); err != nil {
		t.Fatal(err)
	}
	rates, exists, err := store.LoadRates(ctx, "TWD")
	if err != nil || !exists || !reflect.DeepEqual(rates, sampleRates) {
		t.Fatalf("讀回的匯率不同：%+v %v %v", rates, exists, err)
	}
	currencies, exists, err := store.LoadCurrencies(ctx)
	if err != nil || !exists || !reflect.DeepEqual(currencies, sampleCurrencies) {
		t.Fatalf("讀回的幣別清單不同：%+v %v %v", currencies, exists, err)
	}
}

// 欄位名稱是已存資料的格式，改名會讓新版程式讀不到舊資料
func TestItemsUseDocumentedKeysAndFields(t *testing.T) {
	server, store := newDynamoStore(t)
	ctx := context.Background()
	if err := errors.Join(store.SaveRates(ctx, sampleRates), store.SaveCurrencies(ctx, sampleCurrencies)); err != nil {
		t.Fatal(err)
	}
	_, _, _ = store.LoadRates(ctx, "TWD")
	_, _, _ = store.LoadCurrencies(ctx)

	text := func(value string) map[string]any { return map[string]any{"S": value} }
	number := func(value string) map[string]any { return map[string]any{"N": value} }
	expectedItems := []map[string]any{
		{
			"id": text("rates#TWD"), "base": text("TWD"), "source": text("ExchangeRate-API"),
			"updatedAt": number("1766534401"), "nextUpdateAt": number("1766620801"),
			"rates": map[string]any{"M": map[string]any{"JPY": text("4.7123"), "KRW": text("1262.0500")}},
		},
		{
			"id": text("currencies"), "updatedAt": number("1766540000"),
			"codes": map[string]any{"L": []any{text("AED"), text("JPY")}},
		},
	}
	puts, gets := server.Calls("PutItem"), server.Calls("GetItem")
	if len(puts) != 2 || len(gets) != 2 {
		t.Fatalf("寫入 %d 次、讀取 %d 次", len(puts), len(gets))
	}
	for index, expected := range expectedItems {
		if !reflect.DeepEqual(puts[index].Input["Item"], map[string]any(expected)) {
			t.Errorf("寫入的欄位不對：%v", puts[index].Input["Item"])
		}
		if key := map[string]any{"id": expected["id"]}; !reflect.DeepEqual(gets[index].Input["Key"], key) {
			t.Errorf("讀取的鍵不對：%v", gets[index].Input["Key"])
		}
		if puts[index].Input["TableName"] != "example-table" || gets[index].Input["TableName"] != "example-table" {
			t.Error("表名不對")
		}
	}
}

func TestMissingItemsAreReportedAsNotStored(t *testing.T) {
	_, store := newDynamoStore(t)
	if _, exists, err := store.LoadRates(context.Background(), "TWD"); exists || err != nil {
		t.Fatalf("還沒有匯率時得到 %v %v", exists, err)
	}
	if _, exists, err := store.LoadCurrencies(context.Background()); exists || err != nil {
		t.Fatalf("還沒有幣別清單時得到 %v %v", exists, err)
	}
}

func requireCategory(t *testing.T, err error, category string) {
	t.Helper()
	var known *failure.Error
	if !errors.As(err, &known) || known.Category() != category {
		t.Fatalf("得到 %v，分類應為 %s", err, category)
	}
	if strings.Contains(err.Error(), "arn:aws") {
		t.Fatalf("錯誤文字含有資源名稱：%v", err)
	}
}

func TestTableFailuresAreCategorized(t *testing.T) {
	for code, category := range map[string]string{
		"AccessDeniedException":     "access-denied",
		"ResourceNotFoundException": "not-found",
		"ValidationException":       "aws-ValidationException",
	} {
		server, store := newDynamoStore(t)
		server.Fail(code)
		_, _, err := store.LoadRates(context.Background(), "TWD")
		requireCategory(t, err, category)
		requireCategory(t, store.SaveCurrencies(context.Background(), sampleCurrencies), category)
	}
}

func TestTableTimeoutIsBounded(t *testing.T) {
	server, store := newDynamoStore(t)
	if store.timeout != 5*time.Second {
		t.Fatalf("時限是 %v", store.timeout)
	}
	store.timeout = 50 * time.Millisecond
	server.Hang(true)
	_, _, err := store.LoadCurrencies(context.Background())
	requireCategory(t, err, "timeout")
}

// 內容不完整的資料不可以當成匯率回傳
func TestIncompleteItemIsAnError(t *testing.T) {
	for name, change := range map[string]func(*Rates){
		"沒有匯率":     func(r *Rates) { r.Rates = nil },
		"沒有公布時間":   func(r *Rates) { r.UpdatedAt = 0 },
		"沒有下次更新時間": func(r *Rates) { r.NextUpdateAt = 0 },
		"匯率是空的":    func(r *Rates) { r.Rates = map[string]string{"JPY": "", "USD": "0.03"} },
		"匯率的寫法不對":  func(r *Rates) { r.Rates = map[string]string{"JPY": "4.7", "USD": "3e-2"} },
	} {
		_, store := newDynamoStore(t)
		rates := sampleRates
		change(&rates)
		if err := store.SaveRates(context.Background(), rates); err != nil {
			t.Fatal(err)
		}
		_, exists, err := store.LoadRates(context.Background(), "TWD")
		if exists {
			t.Errorf("%s：不應該回傳資料", name)
		}
		requireCategory(t, err, "malformed-item")
	}
	for name, codes := range map[string][]string{"沒有幣別": nil, "幣別是空的": {"JPY", ""}} {
		_, store := newDynamoStore(t)
		if err := store.SaveCurrencies(context.Background(), Currencies{UpdatedAt: 1, Codes: codes}); err != nil {
			t.Fatal(err)
		}
		if _, exists, err := store.LoadCurrencies(context.Background()); exists {
			t.Errorf("%s：不應該回傳資料", name)
		} else {
			requireCategory(t, err, "malformed-item")
		}
	}
}

// 型別不對的內容不可以變成空字串回給 App
func TestWrongElementTypeIsAnError(t *testing.T) {
	_, store := newDynamoStore(t)
	ctx := context.Background()
	if err := errors.Join(
		store.save(ctx, item{
			"id": textValue("rates#TWD"), "base": textValue("TWD"), "updatedAt": numberValue(1), "nextUpdateAt": numberValue(2),
			"rates": &types.AttributeValueMemberM{Value: item{"JPY": numberValue(4), "USD": textValue("0.03")}},
		}),
		store.save(ctx, item{
			"id": textValue("currencies"), "updatedAt": numberValue(1),
			"codes": &types.AttributeValueMemberL{Value: []types.AttributeValue{textValue("JPY"), numberValue(4)}},
		}),
	); err != nil {
		t.Fatal(err)
	}
	_, _, err := store.LoadRates(ctx, "TWD")
	requireCategory(t, err, "malformed-item")
	_, _, err = store.LoadCurrencies(ctx)
	requireCategory(t, err, "malformed-item")
}

// 部署期間與回復之後，程式會讀到另一版寫入的資料：多的欄位要忽略，選填的欄位可以沒有
func TestDataOfAnotherVersionIsReadable(t *testing.T) {
	_, store := newDynamoStore(t)
	ctx := context.Background()
	if err := store.save(ctx, item{
		"id": textValue("rates#TWD"), "base": textValue("TWD"), "updatedAt": numberValue(1), "nextUpdateAt": numberValue(2),
		"rates": &types.AttributeValueMemberM{Value: item{"JPY": textValue("4.7123")}}, "futureField": textValue("example"),
	}); err != nil {
		t.Fatal(err)
	}
	rates, exists, err := store.LoadRates(ctx, "TWD")
	want := Rates{Base: "TWD", UpdatedAt: 1, NextUpdateAt: 2, Rates: map[string]string{"JPY": "4.7123"}}
	if err != nil || !exists || !reflect.DeepEqual(rates, want) {
		t.Fatalf("得到 %+v %v %v", rates, exists, err)
	}
}
