// Package aimodels 提供 AI 摘要的模型選單，內容是編進執行檔的 models.json
package aimodels

import (
	_ "embed"
	"encoding/json/v2"
	"errors"
	"fmt"
	"strings"
)

//go:embed models.json
var menuFile []byte

// Menu 是模型選單，順序就是顯示順序
type Menu struct {
	Providers []Provider `json:"providers"`
}

// Provider 是一個 AI 供應商與它可以選擇的模型
type Provider struct {
	ID           string  `json:"id"`
	DefaultModel string  `json:"defaultModel"`
	Models       []Model `json:"models"`
}

// Model 是一個可以選擇的模型
type Model struct {
	ID   string `json:"id"`
	Name string `json:"name"`
}

// Load 讀取編進執行檔的選單
func Load() (Menu, error) { return parse(menuFile) }

// parse 解析並檢查選單，不合格時回傳的錯誤指出是哪個供應商
func parse(data []byte) (Menu, error) {
	var menu Menu
	if err := json.Unmarshal(data, &menu, json.RejectUnknownMembers(true)); err != nil {
		return Menu{}, fmt.Errorf("aimodels: 選單的格式不對：%w", err)
	}
	if len(menu.Providers) == 0 {
		return Menu{}, errors.New("aimodels: 選單沒有供應商")
	}
	providers := map[string]bool{}
	for _, provider := range menu.Providers {
		if strings.TrimSpace(provider.ID) == "" {
			return Menu{}, errors.New("aimodels: 有供應商沒有識別碼")
		}
		if providers[provider.ID] {
			return Menu{}, fmt.Errorf("aimodels: 供應商 %s 重複", provider.ID)
		}
		providers[provider.ID] = true
		if err := provider.validate(); err != nil {
			return Menu{}, fmt.Errorf("aimodels: 供應商 %s %w", provider.ID, err)
		}
	}
	return menu, nil
}

// validate 檢查一個供應商的模型，錯誤文字接在供應商名稱之後
func (p Provider) validate() error {
	if len(p.Models) == 0 {
		return errors.New("沒有模型")
	}
	models := map[string]bool{}
	for _, model := range p.Models {
		switch {
		case strings.TrimSpace(model.ID) == "":
			return errors.New("有模型沒有識別碼")
		case strings.TrimSpace(model.Name) == "":
			return fmt.Errorf("的模型 %s 沒有顯示名稱", model.ID)
		case models[model.ID]:
			return fmt.Errorf("的模型 %s 重複", model.ID)
		}
		models[model.ID] = true
	}
	if !models[p.DefaultModel] {
		return fmt.Errorf("的預設模型 %q 不在模型清單內", p.DefaultModel)
	}
	return nil
}
