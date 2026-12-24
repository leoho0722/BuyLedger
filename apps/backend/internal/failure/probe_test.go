package failure

import "testing"

func TestProbeFailsOnPurpose(t *testing.T) { t.Fatal("確認 CI 會擋下失敗的測試") }
