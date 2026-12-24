package rates

import (
	"regexp"
	"strconv"
	"strings"
)

var (
	// jsonNumber 是 JSON 的數字，依序分成整數、小數與指數；匯率不會是負數，所以不接受負號
	jsonNumber = regexp.MustCompile(`^(0|[1-9][0-9]*)(?:\.([0-9]+))?(?:[eE]([+-]?[0-9]+))?$`)

	// contractRate 是契約規定的匯率寫法，另外要求大於 0
	contractRate = regexp.MustCompile(`^(0|[1-9][0-9]{0,14})(\.[0-9]{1,20})?$`)
)

// maxExponent 限制移動小數點的距離，契約最多 15 位整數與 20 位小數，更大的指數不可能合格
const maxExponent = 100

// normalize 把供應商的 JSON 數字改寫成契約規定的寫法，不能使用時回傳 false
//
// 沒有指數的數字原樣保留；有指數時只移動文字中的小數點，不做任何數值計算
func normalize(number string) (string, bool) {
	parts := jsonNumber.FindStringSubmatch(number)
	if parts == nil {
		return "", false
	}
	text := number
	if parts[3] != "" {
		exponent, err := strconv.Atoi(parts[3])
		if err != nil || exponent < -maxExponent || exponent > maxExponent {
			return "", false
		}
		text = movePoint(parts[1]+parts[2], len(parts[1])+exponent)
	}
	if !isRate(text) {
		return "", false
	}
	return text, true
}

// isRate 判斷文字是不是契約規定的匯率寫法，而且大於 0
func isRate(text string) bool {
	return contractRate.MatchString(text) && strings.ContainsAny(text, "123456789")
}

// movePoint 把小數點放在第 point 個數字之後，位數不足時補 0
func movePoint(digits string, point int) string {
	if point < 1 {
		digits = strings.Repeat("0", 1-point) + digits
		point = 1
	}
	if point > len(digits) {
		digits += strings.Repeat("0", point-len(digits))
	}
	integer := strings.TrimLeft(digits[:point], "0")
	if integer == "" {
		integer = "0"
	}
	if fraction := digits[point:]; fraction != "" {
		return integer + "." + fraction
	}
	return integer
}
