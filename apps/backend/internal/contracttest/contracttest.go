// Package contracttest 提供讀取與比對契約樣本的測試工具，樣本在 shared/backend-contract/
package contracttest

import (
	"bytes"
	"encoding/json"
	"os"
	"path/filepath"
	"reflect"
	"runtime"
	"testing"
)

// Directory 回傳契約樣本的目錄
func Directory(t testing.TB) string {
	t.Helper()
	_, file, _, ok := runtime.Caller(0)
	if !ok {
		t.Fatal("找不到原始碼的位置")
	}
	return filepath.Join(filepath.Dir(file), "..", "..", "..", "..", "shared", "backend-contract")
}

// Load 讀取一份樣本，name 是相對於樣本目錄的檔名
func Load(t testing.TB, name string) []byte {
	t.Helper()
	data, err := os.ReadFile(filepath.Join(Directory(t), name))
	if err != nil {
		t.Fatalf("讀取契約樣本失敗：%v", err)
	}
	return data
}

// Decode 把 JSON 解析成 map、slice 與 json.Number，數字保留原本的文字
func Decode(t testing.TB, data []byte) any {
	t.Helper()
	decoder := json.NewDecoder(bytes.NewReader(data))
	decoder.UseNumber()
	var value any
	if err := decoder.Decode(&value); err != nil {
		t.Fatalf("不是合法的 JSON：%v\n%s", err, data)
	}
	return value
}

// RequireSample 確認 body 和樣本的內容相同，不比較空白與欄位順序
func RequireSample(t testing.TB, name string, body string) {
	t.Helper()
	if !reflect.DeepEqual(Decode(t, []byte(body)), Decode(t, Load(t, name))) {
		t.Fatalf("輸出和樣本 %s 不同：\n%s", name, body)
	}
}
