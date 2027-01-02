package rates

import (
	"context"
	"maps"
	"slices"
	"strconv"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb/types"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/failure"
)

// tableTimeout 是一次讀寫的時限，包含 SDK 的重試
const tableTimeout = 5 * time.Second

// errMalformedItem 代表資料表內的一筆資料缺少必要的欄位，或內容不能使用
var errMalformedItem = failure.New("malformed-item", nil)

// DynamoStore 把匯率與幣別清單存在一張 DynamoDB 資料表，以字串 id 為分割鍵
//
// 存的是欄位，不是組好的回應：契約增加欄位或回復到舊版程式時，已存的資料都還能使用
type DynamoStore struct {
	client  *dynamodb.Client
	table   string
	timeout time.Duration
}

// NewDynamoStore 建立 DynamoStore
func NewDynamoStore(client *dynamodb.Client, table string) *DynamoStore {
	return &DynamoStore{client: client, table: table, timeout: tableTimeout}
}

// item 是資料表的一筆資料
type item map[string]types.AttributeValue

// LoadRates 讀取一個基準幣別的匯率
func (s *DynamoStore) LoadRates(ctx context.Context, base string) (Rates, bool, error) {
	stored, err := s.load(ctx, ratesID(base))
	if err != nil || stored == nil {
		return Rates{}, false, err
	}
	rates := Rates{
		Base:         stored.text("base"),
		UpdatedAt:    stored.number("updatedAt"),
		NextUpdateAt: stored.number("nextUpdateAt"),
		Source:       stored.text("source"),
		Rates:        stored.textMap("rates"),
	}
	if rates.Base != base || rates.UpdatedAt <= 0 || rates.NextUpdateAt <= 0 || len(rates.Rates) == 0 ||
		slices.ContainsFunc(slices.Collect(maps.Values(rates.Rates)), func(rate string) bool { return !isRate(rate) }) {
		return Rates{}, false, errMalformedItem
	}
	return rates, true, nil
}

// SaveRates 存下一個基準幣別的匯率，取代原本的資料
func (s *DynamoStore) SaveRates(ctx context.Context, rates Rates) error {
	values := make(map[string]types.AttributeValue, len(rates.Rates))
	for code, rate := range rates.Rates {
		values[code] = textValue(rate)
	}
	return s.save(ctx, item{
		"id":           textValue(ratesID(rates.Base)),
		"base":         textValue(rates.Base),
		"updatedAt":    numberValue(rates.UpdatedAt),
		"nextUpdateAt": numberValue(rates.NextUpdateAt),
		"source":       textValue(rates.Source),
		"rates":        &types.AttributeValueMemberM{Value: values},
	})
}

// LoadCurrencies 讀取幣別清單
func (s *DynamoStore) LoadCurrencies(ctx context.Context) (Currencies, bool, error) {
	stored, err := s.load(ctx, currenciesID)
	if err != nil || stored == nil {
		return Currencies{}, false, err
	}
	currencies := Currencies{UpdatedAt: stored.number("updatedAt"), Codes: stored.textList("codes")}
	if currencies.UpdatedAt <= 0 || len(currencies.Codes) == 0 || slices.Contains(currencies.Codes, "") {
		return Currencies{}, false, errMalformedItem
	}
	return currencies, true, nil
}

// SaveCurrencies 存下幣別清單，取代原本的資料
func (s *DynamoStore) SaveCurrencies(ctx context.Context, currencies Currencies) error {
	codes := make([]types.AttributeValue, 0, len(currencies.Codes))
	for _, code := range currencies.Codes {
		codes = append(codes, textValue(code))
	}
	return s.save(ctx, item{
		"id":        textValue(currenciesID),
		"updatedAt": numberValue(currencies.UpdatedAt),
		"codes":     &types.AttributeValueMemberL{Value: codes},
	})
}

func (s *DynamoStore) load(ctx context.Context, id string) (item, error) {
	ctx, cancel := context.WithTimeout(ctx, s.timeout)
	defer cancel()
	output, err := s.client.GetItem(ctx, &dynamodb.GetItemInput{
		TableName: aws.String(s.table),
		Key:       item{"id": textValue(id)},
	})
	if err != nil {
		return nil, failure.FromAWS(err)
	}
	return output.Item, nil
}

func (s *DynamoStore) save(ctx context.Context, value item) error {
	ctx, cancel := context.WithTimeout(ctx, s.timeout)
	defer cancel()
	if _, err := s.client.PutItem(ctx, &dynamodb.PutItemInput{TableName: aws.String(s.table), Item: value}); err != nil {
		return failure.FromAWS(err)
	}
	return nil
}

func textValue(text string) types.AttributeValue {
	return &types.AttributeValueMemberS{Value: text}
}

func numberValue(number int64) types.AttributeValue {
	return &types.AttributeValueMemberN{Value: strconv.FormatInt(number, 10)}
}

// 以下讀取欄位，欄位不存在或型別不同時回傳零值，由呼叫端判斷資料是否完整

func (i item) text(name string) string {
	return textOf(i[name])
}

func (i item) number(name string) int64 {
	value, ok := i[name].(*types.AttributeValueMemberN)
	if !ok {
		return 0
	}
	number, err := strconv.ParseInt(value.Value, 10, 64)
	if err != nil {
		return 0
	}
	return number
}

func (i item) textMap(name string) map[string]string {
	value, ok := i[name].(*types.AttributeValueMemberM)
	if !ok {
		return nil
	}
	texts := make(map[string]string, len(value.Value))
	for key, entry := range value.Value {
		texts[key] = textOf(entry)
	}
	return texts
}

func (i item) textList(name string) []string {
	value, ok := i[name].(*types.AttributeValueMemberL)
	if !ok {
		return nil
	}
	texts := make([]string, 0, len(value.Value))
	for _, entry := range value.Value {
		texts = append(texts, textOf(entry))
	}
	return texts
}

func textOf(value types.AttributeValue) string {
	text, ok := value.(*types.AttributeValueMemberS)
	if !ok {
		return ""
	}
	return text.Value
}
