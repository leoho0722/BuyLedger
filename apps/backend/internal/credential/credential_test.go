package credential

import (
	"bytes"
	"crypto/ecdh"
	"crypto/hpke"
	"crypto/rand"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"testing"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/contracttest"
)

const info = "buyledger/v1/ai-credentials/anthropic"

func newPrivateKey(t *testing.T) hpke.PrivateKey {
	t.Helper()
	key, err := hpke.DHKEM(ecdh.X25519()).GenerateKey()
	if err != nil {
		t.Fatal(err)
	}
	return key
}

func open(key hpke.PrivateKey, info string, sealed []byte) (string, error) {
	plaintext, err := hpke.Open(key, hpke.HKDFSHA256(), hpke.AES256GCM(), []byte(info), sealed)
	return string(plaintext), err
}

func seal(t *testing.T, key hpke.PrivateKey) []byte {
	t.Helper()
	recipient, err := ParseRecipient(key.PublicKey().Bytes())
	if err != nil {
		t.Fatal(err)
	}
	sealed, err := recipient.Seal("anthropic", "test-token-not-real")
	if err != nil {
		t.Fatal(err)
	}
	return sealed
}

// spectra-scenario: backend-ai-service / An app instance obtains the credential
func TestOwnerOfPublicKeyOpensSealedKey(t *testing.T) {
	key := newPrivateKey(t)
	sealed := seal(t, key)
	if plaintext, err := open(key, info, sealed); err != nil || plaintext != "test-token-not-real" {
		t.Fatalf("解開的內容是 %q，錯誤 %v", plaintext, err)
	}
	// 32 bytes 封裝金鑰、明文，以及 16 bytes 的驗證標籤
	if expected := 32 + len("test-token-not-real") + 16; len(sealed) != expected {
		t.Fatalf("長度是 %d，應為 %d", len(sealed), expected)
	}
	if bytes.Contains(sealed, []byte("test-token-not-real")) {
		t.Fatal("封裝後的內容含有明文")
	}
}

// spectra-scenario: backend-ai-service / Another key pair cannot open the response
func TestSealedKeyIsBoundToKeyPairAndPurpose(t *testing.T) {
	key := newPrivateKey(t)
	sealed := seal(t, key)
	if _, err := open(newPrivateKey(t), info, sealed); err == nil {
		t.Error("別的私鑰不應該解得開")
	}
	for _, other := range []string{"", "buyledger/v1/ai-credentials/openai", "buyledger/v2/ai-credentials/anthropic"} {
		if _, err := open(key, other, sealed); err == nil {
			t.Errorf("info 是 %q 時不應該解得開", other)
		}
	}
}

// spectra-scenario: backend-ai-service / Two requests with the same public key
func TestSealingTwiceGivesDifferentResults(t *testing.T) {
	key := newPrivateKey(t)
	if bytes.Equal(seal(t, key), seal(t, key)) {
		t.Fatal("兩次封裝的結果應該不同")
	}
}

// spectra-scenario: backend-ai-service / An unusable public key / request validation
func TestUnusablePublicKeysAreRejected(t *testing.T) {
	// 階數很小的點會讓共用密鑰固定為 0，任何人都算得出來 (RFC 7748 第 7 節)
	lowOrder, err := hex.DecodeString("e0eb7a7c3b41b8ae1656e3faf19fc46ada098deb9c32b1fd866205165f49b800")
	if err != nil {
		t.Fatal(err)
	}
	random := make([]byte, 33)
	if _, err := rand.Read(random); err != nil {
		t.Fatal(err)
	}
	for name, publicKey := range map[string][]byte{
		"沒有內容": nil, "31 bytes": random[:31], "33 bytes": random, "32 個 0": make([]byte, 32), "階數很小的點": lowOrder,
	} {
		if _, err := ParseRecipient(publicKey); err == nil {
			t.Errorf("%s：應該回傳錯誤", name)
		}
	}
}

type sealedSample struct {
	PrivateKey []byte `json:"privateKey"`
	PublicKey  []byte `json:"publicKey"`
	Info       string `json:"info"`
	SealedKey  []byte `json:"sealedKey"`
	Plaintext  string `json:"plaintext"`
}

// spectra-scenario: backend-ai-service / Swift and Kotlin read the shared sealed sample
func TestSharedSampleIsConsistent(t *testing.T) {
	data := contracttest.Load(t, "sealed-key.json")
	var sample sealedSample
	if err := json.Unmarshal(data, &sample); err != nil {
		t.Fatal(err)
	}
	key, err := hpke.DHKEM(ecdh.X25519()).NewPrivateKey(sample.PrivateKey)
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(key.PublicKey().Bytes(), sample.PublicKey) {
		t.Error("從私鑰導出的公鑰和樣本不同")
	}
	if sample.Info != info {
		t.Errorf("樣本的 info 是 %q", sample.Info)
	}
	if plaintext, err := open(key, sample.Info, sample.SealedKey); err != nil || plaintext != sample.Plaintext {
		t.Errorf("解開的內容是 %q，錯誤 %v", plaintext, err)
	}
	// 請求與回應的樣本使用同一組資料，用戶端可以拿這把私鑰走完整個流程
	var request struct{ PublicKey string }
	if err := json.Unmarshal(contracttest.Load(t, "ai-credentials-request.json"), &request); err != nil {
		t.Fatal(err)
	}
	if request.PublicKey != base64.StdEncoding.EncodeToString(sample.PublicKey) {
		t.Error("請求的樣本和 sealed-key.json 不一致")
	}
	for _, name := range []string{"ai-credentials.json", "ai-credentials-api-key.json", "ai-credentials-unknown-type.json"} {
		var response struct{ SealedKey string }
		if err := json.Unmarshal(contracttest.Load(t, name), &response); err != nil {
			t.Fatal(err)
		}
		if response.SealedKey != base64.StdEncoding.EncodeToString(sample.SealedKey) {
			t.Errorf("%s 和 sealed-key.json 不一致", name)
		}
	}
}
