<!-- SPECTRA:START v1.6.0 -->

# Spectra Instructions

This project uses Spectra for Spec-Driven Development(SDD). Specs live in `openspec/specs/`, change proposals in `openspec/changes/`.

## Skills

Each `/spectra-*` skill carries its own trigger description; these are the groups:

- Shape and plan → `/spectra-discuss`, `/spectra-map`, `/spectra-propose`
- Continue tasks for an identified change → `/spectra-apply`
- Update requirements or plans for an identified change → `/spectra-ingest`
- Quality gate → `/spectra-verify`, `/spectra-review`, `/spectra-analyze`, `/spectra-audit`, `/spectra-drift`, `/spectra-debug`
- Finish → `/spectra-archive`, `/spectra-commit`

Explicit skill invocation takes precedence. Apply existing authorization within its unchanged scope.

## Workflow

discuss? → propose → apply ⇄ ingest → verify / review → archive

- `discuss` is optional — skip if requirements are clear
- `map` takes the place of `discuss` when the open decisions need more than one session
- Requirements change mid-work? `ingest` → resume `apply`. When the user drafted the change in plan mode, that plan is the `ingest` source.

## Parked Changes

Changes can be parked（暫存）— temporarily moved out of `openspec/changes/`. Parked changes won't appear in `spectra list` but can be found with `spectra list --parked`. To restore: `spectra unpark <name>`. The `/spectra-apply` and `/spectra-ingest` skills disclose parking and restore when the named operation is already explicitly requested; respect a known refusal, otherwise ask for missing authorization.

<!-- SPECTRA:END -->

# 儲存庫指引

<!-- 維護提示 (HTML 註解不進 context)：每行自問「刪掉會讓 Claude 出錯嗎」，不會就刪；全檔維持 200 行以內；只在單一目錄適用的規則移到該目錄的 CLAUDE.md 或 .claude/rules/；/doctor 可提議修剪 -->

本檔只放**跨平台通用規範**；各平台與 shared 模組的技術棧硬規則與隱性 gotcha 一律放該目錄的 `CLAUDE.md`，不在本檔重複。

**新增或取捨功能前，先讀 [`docs/PRODUCT.md`](docs/PRODUCT.md)；改到畫面、互動或介面文字前，先讀 [`docs/DESIGN.md`](docs/DESIGN.md)**。

**改到或審查下列範圍前，先讀 [`docs/SECURITY.md`](docs/SECURITY.md) (安全原則、不能信任的來源與已接受的風險)**：後端與憑證、AI 摘要、帳本保護、照片與備份、送到第三方的資料與同意、CI 與部署、發佈流程。

## Monorepo 佈局

- **可部署單元放 `apps/<platform>/`，跨平台共享內容放 `shared/`**；`openspec/`、`docs/`、`assets/` 與管轄所有平台的 `.github/` (CI workflow，見 `.github/workflows/ci.yml`) 留在根目錄，不依平台分拆。
- **不留 stub**：新平台動工時才建立目錄；repo 不放空目錄或占位檔，文件與設定中的路徑引用須與實際佈局一致。
- **新平台動工第一件事是建立該平台目錄的 `CLAUDE.md`**。

## 規格 (openspec)

- **`<!-- @trace -->` 區塊不可信、不可手改**：它是歸檔工具自動產生並重寫的歷史紀錄，所列路徑未經驗證；判斷程式碼現況一律搜尋程式碼本身。
- **跨領域政策型規格**的 Purpose 說明涵蓋範圍，並指名至少一份不涵蓋的相鄰規格。目錄名已界定範圍的功能型規格可保留工具樣板，這是已記錄的留白，不是待補缺陷。

## 程式碼審查

適用於所有 PR，不限 KMP 遷移；遷移期間另有審查者、時機與合併條件的規定，見「KMP 遷移期間」。

- **每個 PR 合併前以 `/code-review` 審完整 diff，呼叫時寫明等級**：符合多項取最高的，不確定時用 `high`。等級與理由寫進該 change 的紀錄，沒有 change 時寫進 PR 描述。
  - `max`、`ultra`：只在使用者指定時用，`ultra` 只能由使用者啟動。會刪除或無法還原使用者資料的修改仍用 `xhigh`，可以在回報時建議加跑，不停下來等。
  - `xhigh`：金額計算、資料的匯入／寫入／遷移／還原、資料庫版本、憑證與後端權限、發版流程。
  - `high`：其他程式與測試、CI、建置設定、依賴套件、`openspec/` 的規格，以及 `CLAUDE.md`、`.claude/rules/`、skill 等 agent 規則。
  - `medium`：只改給人看的說明文件、文案或註解。
  - `low`：只改錯字、排版或版號。
- **複查只看修正的差異**，等級依修正的內容決定。
- **一次審查預設一個審查者看完整 diff**：大到一個審查者讀不完時才依模組分組，每個檔案只歸一組，並另由一個審查者看完整 diff，重點是跨組的介面與呼叫端。架構審查另計。
- **只另派審查者驗證列為必修、而且主對話無法自行確認的發現**，同一組的放在同一次驗證；建議由主對話判斷。

## KMP 遷移期間

完整規則見 `openspec/` 的 `kmp-migration-governance` 規格，摘要見 root `README.md` 的「KMP 遷移 (3.0.0)」。feature branch 合併進 `main` 之後，移除這一節與 `features/kmp-3.0.0` 有關的項目；獨立審查與決策紀錄的規則在 Phase 5 仍適用。

- **功能開發只進 `features/kmp-3.0.0`，TestFlight build 也只從它出**：phase branch (`kmp/phase-<n>-<名稱>`) 的每個 change 各開一個 PR 合回；`main` 只收必要修正，不出 build，合併後以 PR 併進 feature branch。
- **前一個 change 的 PR 還沒合併時不停下來等**：下一個 change 從那個 PR 的分支切出接著做，PR 描述寫明要先合併哪一個；同一階段內的分支名是 phase branch 加兩位數的 change 編號 (`kmp/phase-1-shared-foundation-03`)。階段的進場條件、觀察期與使用者確認限制的是合併與出 build：`08` 之後的 change 都可以先在自己的分支實作、測試與審查，條件成立後才依序合併。Android 的 change 對 iOS App 行為的每一項改變都列進紀錄，開 PR 前先併入含 `13` 的 feature branch；依內容分成兩個 PR，共用模組與 iOS App 的改動 (`kmp/phase-5-shared`，帶下一個 build 號) 先合併並重出 build，Android App (`kmp/phase-5-android`) 接在後面。
  - 前面的 change 出了修正時，併入之後每個分支並重跑受影響的測試；修正改到需求時，以 `spectra list --parked` 與 `spectra show <name> --deltas-only` 找出之後的 change (包含暫存的) 內同名需求的複本一起更新：複本是整段取代，封存時會把舊文字寫回去。
- **phase branch 開 PR 前，由未參與實作的獨立子代理以 `/code-review` 審完整 diff (以分支切出點為基準)**：動到模組或依賴方向、跨模組或跨平台的介面、資料或畫面狀態的歸屬、兩個平台都讀的檔案格式時，另由 `fable-arch-reviewer` 審查；不需要架構審查時寫明理由。
  - 等級與分組依「程式碼審查」。
  - 審查者、每項發現與取捨寫進該 change 的紀錄；必修項目修正並重跑受影響的測試後才開 PR。
  - 代替使用者做的決定，當下寫進該 change 的 `decisions.md`：項目、決定、理由、替代或更佳做法、證據。財務公式、會改變或刪除既有資料的處理、新的外部服務與合併進 `main` 的 PR 仍由使用者決定；審查與測試通過後，提交、推送與開 PR 直接進行，不再詢問。
- **合併進 `features/kmp-3.0.0` 的 PR 由主對話合併，不再詢問**：只限主對話為遷移開的 PR，其他人開的 PR 與合併進 `main` 的 PR 由使用者決定。下列條件都成立才合併，用 `gh pr merge --merge --match-head-commit <SHA>` 鎖定確認過的提交：
  - 完整 diff 經獨立審查，必修項目都已修正；封存 change 與併入 `main` 的 PR 也要審查。
  - 要合併的提交就是審查過的提交，或之後只多了這次審查的修正、該 change 的 `tasks.md` 與 `decisions.md`、`spectra archive` 的產出、版號，以及併入 feature branch 或要先合併的 PR 的分支；有其他改動或解過衝突時先再審查。修正改到程式碼、規格或規則時，由沒有寫這個修正的審查者複查修正的差異。
    - 複查沒有必修項目就結束，剩下的建議留給之後的 change；同一個 PR 複查第二次仍有必修項目時，由使用者決定如何繼續。
  - 該提交的 CI 全部跑完並成功，只有 workflow 依條件略過的 job 可以是 skipped；還沒有任何 check 時不算通過。
  - 要先合併的 PR 都已合併，而且把 feature branch 目前的提交併進來不會改變檔案樹 (先 `git fetch origin`，`git merge-tree --write-tree <SHA> origin/features/kmp-3.0.0` 的結果要等於 `<SHA>^{tree}`)；會改變時先併入 feature branch 並等 CI 通過。
  - 該階段的進場條件，以及合併前要等的實機安裝、觀察期與使用者確認都已成立，而且記錄了證據。
  - feature branch 沒有因為發版進入凍結；凍結期間只收規格「Migration work flows through one feature branch and per-phase branches」列出的合併，而且每個 PR 都要使用者同意。
  - 行為要等同一階段的下一個 change 才完整 (`06` 要等 `07`)，或幾個 change 共用最後一個的 build 一起實機確認時 (`09` 至 `12`)，先不合併，等這幾個 PR 都只差「前一個 PR 已合併」這項條件時才依序合併，之前 feature branch 仍能出修正版。
  - 共用 build 時只有最後一個 PR 改版號；第一個合併之後到最後一個合併之前不出 build，也不合併其他 PR (後面的 PR 會因此要重新併入並重跑 CI)；實機確認之後依合併的順序封存。

## 協作方式

- **`CLAUDE.md` 與 `.claude/rules/` 只寫現行規則與理由**：事件經過、日期、實測數字、「曾經／先前／已推翻」的沿革不寫進來，沿革留在 commit 與 openspec。
  - 新增條目前先確認刪掉它會讓 Claude 出錯；讀程式碼就能知道的事不寫。
- **一個 change 用一個 worktree 與一個對話**：change 的 PR 開好，而且最新提交的 CI 通過後，才從它的分支切出下一個 change 的 worktree，在新對話進行；同一個 change 不為了換對話而中斷。前一個 PR 已合併時，KMP 遷移的起點依 `kmp-migration-governance`，其他的從目標分支切出。
  - 有先後順序的同一串 change，同一時間只由一個主對話負責，包括前面 PR 的修正、合併與封存：在該 PR 的 worktree 修正，再併入後面的分支。彼此獨立的工作可以另開對話同時進行，不改同一批檔案，也不同時使用同一台模擬器；測試前先確認沒有其他工作在用。
  - 換對話前，結束背景工作，把進度、還沒合併的 PR、還沒完成的檢查與下一步寫進該 change 的 `tasks.md` 與 `decisions.md` 並推送，等最新提交的 CI 通過才移交；之後全部由新對話負責，原對話不再改動。
  - 移交不停下來等：能開新對話的工具就直接開並交代起點；不能時，給使用者一行可以直接貼上的開工指示。
  - spectra 指令在 worktree 內讀寫的是主目錄的 change，不是該 worktree 的檔案：以 worktree 那份為準並提交，勾選 task 直接改該檔；封存時在該分支的獨立 clone 執行，再把產出帶回分支，避免套到主目錄較舊的規格。

## 實際操作驗證

- **改動會影響 App 的畫面或操作、後端的回應，或官網的頁面時，回報完成之前用 `verify` skill 實際執行並操作**；改到 `shared/` 的計算、排序或資料的讀寫時，也用它確認兩個平台顯示的結果相同。做不到的部分在回報寫明，不以測試通過代替。

## 平行開發

實作預設由主對話自己做，派工只在下列情況，且各項改動的檔案不重疊：使用者要求派工或平行開發；KMP 遷移期間有彼此獨立的工作時，可直接派工，不必再問。

- **agent 只改檔案，不 build、不跑測試、不做 git 寫入**：Codex 只允許語法檢查 (Swift 為 `swiftc -parse`)；建置、測試與勾選 task 由主對話依序執行，同一時間只跑一組測試。
  - agent 回報 API 或網路等環境錯誤時告知使用者，不反覆重派。
- **以子代理實作時指定實作用的 agent**：一般修改用 `sonnet-xhigh-implementer`，機械式修改用 `haiku-max-implementer`；`general-purpose` 沿用主對話的模型，用量較高，只用在需要跨檔案設計判斷、又必須平行進行的工作，並在紀錄寫明理由。
- **同時進行的任務改的檔案不可重疊**：每次派工前後比對 `git status --short`，確認改動歸屬。
  - 會自動接受修改的 agent 做唯讀審查時，前後另比對檔案雜湊，確認沒被改。
- **審查 (含 style 閘門) 交給未參與該次實作的 agent，主對話同時審查**：審查者唯讀檢查並逐檔逐條做 style 閘門，主對話自行審查架構、正確性、測試與風格，再合併取捨。
  - 參與實作的 agent 不算獨立審查者，與它同一個 agent 定義的子代理也不算 (例如由 `haiku-max-implementer` 實作時，不再另開 `haiku-max-implementer` 子代理做 style 閘門)。
- **規劃 change 時切出可平行的任務** (`/spectra-propose`、`/spectra-ingest`)：
  - 每個 `[after:]` 都寫明理由 (真依賴或改同一檔)；會被多數任務改到的熱點檔集中在少數任務先改完。
  - `tasks.md` 開頭寫明平行組、各組改的檔案與實作分工 (誰實作、誰審查)。
- **紀錄寫明決策來源**：agent 選定寫該 agent，主對話代選寫主對話，使用者明確回覆才寫使用者；agent 回報裡的「使用者選擇」不照抄。
  - 使用者授權主對話自選時，每項仍記錄遇到的問題、採用的方案 (含未採用的替代與理由) 與驗證證據，並在回覆中主動告知：授權不等於免報告。

## 產品政策 (跨平台)

- **UI 寧可顯示空狀態也不顯示假資料**：API 失敗或無資料時顯示「—」、「尚無可用匯率資料」、「尚未有足夠可用於分析的資料」等空狀態，不繪空圖表、不退回 hardcoded 數字。
- **幣別清單動態載入、不可 hardcode**。
- **介面文字不用開發用詞** (如「共用資料庫」、「SwiftData」、「Store」)：改用使用者看得懂的說法，如「帳本」；兩個平台用同一個詞。
- **顯示方式以各平台原生的做法為主，文字與行為要一致**：sheet 或全螢幕、滑動刪除或按鈕可以不同；不在單一平台多加另一邊沒有的功能。
- **筆數不加千分位**：筆數不是金額。

## 環境相依性與依賴注入

- 任何讀取「現在」時間、locale、時區、UUID、隨機數的 production code 一律走依賴注入，不直接呼叫系統 API (dependency 註冊處除外)；測試注入固定值確保跨機器一致。注入機制與具體規則見各平台 `CLAUDE.md` 與 `.claude/rules/`。

## 程式風格通用規範

各語言／框架慣例不在此重述；以下規則跨平台一體適用，同時約束 UI 顯示字串與正體中文註解。

### 標點與空格

- **一律半形括號 `()`**，不用全形 `（）`。
- **中文與半形內容之間補一個半形空格**：括號、英數、inline-code backtick 緊貼 CJK 時於外側補空格，例如 `收款金額 (NT $)`、`` `nonisolated` (不是 `MainActor`) ``。
- **不補空格的情況**：相鄰為空白、全形標點 (，。、；：！？「」)、引號或行邊界時不補，例如 `Text("(TWD)")`；括號內側也不補，`(NT $)` 而非 `( NT $ )`。
- **Markdown 粗體例外**：`**` 前後不補空格以免破壞語法，`**計算** (彙總)` 可、`**計算 **(彙總)` 不可。
- **不使用破折號 (——)**：改用 ：、，、； 或拆句；既有內容不為此主動回頭改。

### 測試替身

- **通用的測試替身以 `Mock` 開頭，不用 `Fake` 或 `Stub`** (Go 不匯出的型別為 `mock`)；只做一件特定的事時照它做的事命名，例如 `Recording…`、`Scripted…`、`InMemory…`、`Failing…`；iOS 的 UI 測試模式用 `BLUITest…`。

### 註解

- 一律以正體中文撰寫，語氣接近官方文件。
- **一句話講清楚原因或要避開的問題**，不逐步解釋機制；不引用 openspec 的 task 編號、design 決策或 change 名稱。
- **結尾不加中文句號 (。)**：`//`／`///`／`/* */` 皆然，句中分隔用的 。 保留。此規範只約束程式碼註解，不含 Markdown 等散文。

## 文件同步

每次功能開發、調整或修正，提交前對照 `git status --short` 逐列檢查本次 diff 是否命中下表，命中就先同步對應文件再提交：文件落後於程式碼時，下一次協作會照過時的描述做。審視結論寫成「有影響，已同步」或「確認無文件影響」。

| 本次 diff 若包含 | 必須同步的文件 |
| --- | --- |
| 新的硬規則、gotcha、慣例 (踩到的雷、不可違反的限制) | 對應層級的 `CLAUDE.md` 或 `.claude/rules/` (通用 → root；平台或 shared 模組專屬 → 該目錄；只涉特定子目錄 → 規則檔) |
| 技術棧、外部服務、API key 或環境設定變動 | 平台 `README.md` 的技術棧／開發環境設定 (含 `Config.example.xcconfig` 等範本檔) |
| 目錄結構、feature 模組、build / test 指令變動 | 平台 `README.md` 的專案結構／Build & Run；跨平台佈局變動另須 root `README.md` |
| 外部來源、第三方服務、憑證、公開路由或送出的資料變動 | `docs/SECURITY.md` |
| 讓既有規則或描述失效的行為改變 | 刪除或改寫過時內容：與現況矛盾的文件比缺文件更糟 |

歸屬依受眾分工：`CLAUDE.md` 收 AI 協作硬規則，`README.md` 收人類開發指南。

## Commit 風格

- 標題為正體中文 Conventional Commits `<type>(<scope>): <描述>`，type 用 `feat`／`fix`／`refactor`／`docs`／`chore`／`ci`／`test`／`style`；body 用列點。
- **body 的中文標點用全形** (，；：)，分隔用的斜線也用全形 `／` (如 `apps／ios`、`README／CLAUDE.md`)；括號依「標點與空格」用半形，箭頭 `→` 前後各空一格 (`V13 → V15`)。
  - 標題的 `()` 與 `:` 是 Conventional Commits 語法，維持半形；body 內的程式碼 token (如 `@Attribute(originalName:)`) 保持原樣。
- 由 Claude 建立或 amend 的 commit 結尾加 Co-Authored-By trailer：display name 是當次實際使用的模型名 (直接接在 `Claude` 之後、不加角括號)，email 固定 `noreply@anthropic.com`；不回溯修改既有提交。

```text
refactor(time): 目前時間改由 AppPlatform 傳入

- AppPlatform 新增 now，正式 App 使用系統時間
- MigrationAssembly／AppSession 由 init 收到 now
- 新增 TestEnvironment.fixedNow 給 unit test 共用

Co-Authored-By: Claude Opus 5 (1M Context) <noreply@anthropic.com>
```
