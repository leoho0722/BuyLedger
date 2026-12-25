package rates

import (
	"encoding/json"
	"testing"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/contracttest"
)

// 用戶端以同一份清單測試自己的解析，三邊接受的寫法才會相同
func TestRateStringsMatchTheContract(t *testing.T) {
	var sample struct{ Valid, Invalid []string }
	if err := json.Unmarshal(contracttest.Load(t, "rate-strings.json"), &sample); err != nil {
		t.Fatal(err)
	}
	if len(sample.Valid) == 0 || len(sample.Invalid) == 0 {
		t.Fatal("清單是空的")
	}
	for _, text := range sample.Valid {
		if !isRate(text) {
			t.Errorf("%q 應該可以使用", text)
		}
	}
	for _, text := range sample.Invalid {
		if isRate(text) {
			t.Errorf("%q 不應該可以使用", text)
		}
	}
}

// spectra-scenario: backend-exchange-rates / A rate without an exact binary form / provider number to returned text
func TestNumberIsRewrittenWithoutChangingItsValue(t *testing.T) {
	cases := map[string]string{
		"4.7123":                    "4.7123",
		"1":                         "1",
		"0.03174":                   "0.03174",
		"1262.0500":                 "1262.0500",
		"1.2e-5":                    "0.000012",
		"3.5E2":                     "350",
		"3.5e+2":                    "350",
		"0.35e2":                    "35",
		"0.035E1":                   "0.35",
		"12.345e1":                  "123.45",
		"12.50e1":                   "125.0",
		"1e0":                       "1",
		"1e14":                      "100000000000000",
		"1e-20":                     "0.00000000000000000001",
		"100e-2":                    "1.00",
		"0.00e2":                    "",
		"0":                         "",
		"0.000":                     "",
		"-1.5":                      "",
		"-0":                        "",
		"1e15":                      "",
		"1e-21":                     "",
		"1e99999999":                "",
		"1e-9999999999999999999999": "",
		"999999999999999":           "999999999999999",
		"1000000000000000":          "",
		"0.00000000000000000001":    "0.00000000000000000001",
		"0.000000000000000000001":   "",
		"1.00000000000000000001":    "1.00000000000000000001",
		"1.000000000000000000000":   "",
		"":                          "",
		"abc":                       "",
		"1.":                        "",
		".5":                        "",
		"01":                        "",
		"1e":                        "",
		`"1"`:                       "",
	}
	for number, expected := range cases {
		text, usable := normalize(number)
		if text != expected || usable != (expected != "") {
			t.Errorf("%q 改寫成 %q (%v)，應為 %q", number, text, usable, expected)
		}
	}
}
