package main

import (
	"fmt"
	"maps"
	"slices"
	"testing"

	"github.com/leoho0722/BuyLedger/apps/backend/internal/templatetest"
)

func TestTemplateSetsEveryRequiredVariable(t *testing.T) {
	want := slices.Sorted(maps.Keys(environment()))
	if got := templatetest.Load(t).EnvironmentVariables(t, "RefreshRatesFunction"); !slices.Equal(got, want) {
		t.Fatalf("模板設定了 %v，程式需要 %v", got, want)
	}
}

// 排程的執行不可以強制查詢，否則每小時都會用掉供應商的額度
func TestScheduledRunDoesNotForceAQuery(t *testing.T) {
	input := fmt.Sprint(templatetest.Load(t).Property(t, "RefreshRatesSchedule", "Target", "Input"))
	f := newFixture(t)
	for range 2 {
		if report, succeeded := f.invoke(t, input); !succeeded {
			t.Fatalf("得到 %+v", report)
		}
	}
	if queries := len(f.upstream.headers); queries != 2 {
		t.Fatalf("資料還沒到期時仍查詢，共 %d 次", queries)
	}
}
