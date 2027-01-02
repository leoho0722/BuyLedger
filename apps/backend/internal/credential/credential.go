// Package credential 把 AI 供應商的憑證加密給提出請求的 App
//
// 使用 HPKE (RFC 9180) base mode：DHKEM(X25519, HKDF-SHA256)、HKDF-SHA256、AES-256-GCM
package credential

import (
	"crypto/ecdh"
	"crypto/hpke"
	"crypto/rand"
	"fmt"
)

// infoPrefix 接上供應商代碼後是 HPKE 的 info，加密的內容因此不能挪作其他用途
const infoPrefix = "buyledger/v1/ai-credentials/"

// Recipient 是一個 App 實例的公鑰
type Recipient struct {
	publicKey hpke.PublicKey
}

// ParseRecipient 檢查 32 bytes 的 X25519 公鑰，不能使用時回傳錯誤
func ParseRecipient(publicKey []byte) (*Recipient, error) {
	point, err := ecdh.X25519().NewPublicKey(publicKey)
	if err != nil {
		return nil, fmt.Errorf("credential: 公鑰格式不對：%w", err)
	}
	// NewPublicKey 只檢查長度。試做一次金鑰交換，共用密鑰會固定為 0 的公鑰在這裡就會失敗，不必等到取得憑證之後
	trial, err := ecdh.X25519().GenerateKey(rand.Reader)
	if err != nil {
		return nil, fmt.Errorf("credential: 產生金鑰失敗：%w", err)
	}
	if _, err := trial.ECDH(point); err != nil {
		return nil, fmt.Errorf("credential: 公鑰不能使用：%w", err)
	}
	key, err := hpke.NewDHKEMPublicKey(point)
	if err != nil {
		return nil, fmt.Errorf("credential: 公鑰不能使用：%w", err)
	}
	return &Recipient{publicKey: key}, nil
}

// Seal 加密憑證，回傳 32 bytes 的封裝金鑰接密文；每次使用新的臨時金鑰，結果都不同
func (r *Recipient) Seal(provider, credential string) ([]byte, error) {
	sealed, err := hpke.Seal(r.publicKey, hpke.HKDFSHA256(), hpke.AES256GCM(), []byte(infoPrefix+provider), []byte(credential))
	if err != nil {
		return nil, fmt.Errorf("credential: 加密失敗：%w", err)
	}
	return sealed, nil
}
