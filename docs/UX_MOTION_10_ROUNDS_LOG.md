# VetMap 10 輪自主 UX 及 Apple 級動效優化記錄

原則：
1. **複雜留給系統，用戶體驗至高無上**（系統能判斷的不留給用戶、此刻沒用的不出現、能替人做的直接做、處處一致、按下去有回應並可收回、不打斷手上的事、常用好做且破壞操作難誤碰、界面自己說明自己）。
2. **Apple 級動效（按狀態變化審計）**：解釋來源與去向、統一 `AppMotion` 曲線語言、克制不搶戲、跟手且可打斷、不付性能代價、尊重 `appReduceMotion`、支援手機／寬屏／深淺色。
3. **紅線**：不寫入 Firebase production、不部署規則／Functions、不 push GitHub、不改動 ASC；嚴禁在可捲動卡片上使用 `.pressScale()` 或 `DragGesture`；私隱／登出／封鎖內容立即清除不作延遲動畫。

| 輪次 | 範圍 | 目標檔案 | 狀態 | 驗證摘要 |
| --- | --- | --- | --- | --- |
| Round 1 | 統一動效語言、觸感基礎與全局系統狀態 | `OrganicTexture.swift`, `Haptics.swift`, `FavoriteButton.swift`, `EmptyStateView.swift`, `ErrorView.swift`, `ContentView.swift`, `ClinicListView.swift` | DONE | Node 115/115 · VetMapTests 138/138 |
| Round 2 | 地圖探索、急需模式與底部診所輪播 | `ClinicMapView.swift`, `ClinicRowView.swift`, `ClinicFilterControls.swift` | DONE | Node 115/115 · VetMapTests 138/138 |
| Round 3 | 診所列表、瀏覽模式、三院比較與離線緊急聯絡 | `ClinicListView.swift`, `ClinicListRowView.swift`, `ClinicComparisonView.swift`, `EmergencyContactsView.swift` | DONE | Node 115/115 · VetMapTests 138/138 |
| Round 4 | 診所詳情頁、評價列表與收費報價 | `ClinicDetailView.swift`, `ReviewListView.swift`, `ReviewRowView.swift`, `QuoteListView.swift` | DONE | Node 115/115 · VetMapTests 138/138 |
| Round 5 | 社群提交表單（新增診所／評價／報價） | `AddClinicView.swift`, `AddReviewView.swift`, `AddQuoteView.swift` | DONE | Node 115/115 · VetMapTests 138/138 |
| Round 6 | 寵物護理主頁、檔案、就診記錄與家庭共享 | `PetCareHomeView.swift`, `PetVisitsView.swift`, `PetCareSharingView.swift` | DONE | Node 115/115 · VetMapTests 138/138 |
| Round 7 | 寵物開支、本地提醒與私人附件 | `PetExpensesView.swift`, `PetRemindersView.swift`, `PetAttachmentsView.swift` | DONE | Node 115/115 · VetMapTests 138/138 |
| Round 8 | 即時訊息與診所聯絡名片 | `ChatListView.swift`, `ChatThreadView.swift`, `ChatClinicPicker.swift` | DONE | Node 115/115 · VetMapTests 138/138 |
| Round 9 | 服務與保險、個人主頁、支持開發、貢獻與引導 | `ProductsTab.swift`, `ProductListView.swift`, `ProductDetailView.swift`, `InsuranceListView.swift`, `InsuranceDetailView.swift`, `ProfileTab.swift`, `SupportDeveloperView.swift`, `AccountSettingsView.swift`, `OnboardingView.swift`, `MyContributionsView.swift` | DONE | Node 115/115 · VetMapTests 138/138 |
| Round 10 | 全域一致性、深淺色／AX5 終檢與管理後台潤飾 | `AdminPortalView.swift`, `ClinicMaintenanceView.swift`, whole-app audit & Obsidian sync | DONE | Node 115/115 · VetMapTests 138/138 |

---

## Round 1 — 統一動效語言、觸感基礎與全局系統狀態 (DONE — 2026-11-27)

- **`VetMap/Utilities/Haptics.swift`**：標記 `@MainActor` 並補齊 `selection()` 與 `warning()` 觸覺反饋。
- **`VetMap/Utilities/OrganicTexture.swift`**：在 `AppMotion` 統一定義 `.snappy`、`press`、`topBannerTransition`，新增無捲動手勢衝突、可即時打斷的 `AppCardButtonStyle`（`.buttonStyle(.appCard)`）與 `.appSnappyMotion(value:)`。
- **`VetMap/Utilities/FavoriteButton.swift`**：為 `FavoriteButton` 與 `CatalogFavoriteButton` 加入 `.contentTransition(.symbolEffect(.replace))`、受 `appReduceMotion` 保護的 `.symbolEffect(.bounce)`，以及心形與載入指示器切換的 `.appSnappyMotion`。
- **`VetMap/Utilities/EmptyStateView.swift` & `VetMap/Views/Clinics/ClinicListView.swift`**：為 `EmptyStateView` 加入 `actionIcon`（使「新增診所」顯示 `plus` 而非重試箭頭）、潤飾港式書面語空狀態引導文案，並加入輕觸反饋。
- **`VetMap/Utilities/ErrorView.swift`**：為關閉與重試按鈕補回 `Haptics.light()` 與完整圓形點擊範圍。
- **`VetMap/ContentView.swift`**：將全寬會遮擋導航欄的離線橫幅升級為 `.safeAreaInset(edge: .top)` 浮動膠囊提示（`AppMotion.topBannerTransition`），不遮擋任何導航或操作按鈕。
- **驗證**：`node --test scripts/*.test.mjs` **115/115 通過**；`VetMapTests`（經 `/private/tmp/vetmap-ux-test` + `/tmp/vetmap-dd` 避開 iCloud `fileproviderd` 鎖）**138/138 通過**。

## Round 2 — 地圖探索、急需模式與底部診所輪播 (DONE — 2026-11-27)

- **`VetMap/Views/Map/ClinicMapView.swift`**：
  - 將裸圖標地圖 Pin 升級為 Apple Maps 風格圓形徽章（白邊＋投影），選中時以 `AppMotion.snappy` 平滑放大 `1.15x`（尊重 `appReduceMotion`）。
  - 頂部搜尋／急需結果計數加入 `.contentTransition(.numericText())` 與 `.appSnappyMotion`。
  - 急需按鈕加入 `.contentTransition(.symbolEffect(.replace))`、`AppMotion.snappy` 與啟動/退出分級觸覺（`Haptics.medium()`／`Haptics.light()`）；切換一般篩選與急需上下文／離線聯絡卡時補上 `.appReveal()`。
  - 點選地圖卡片切換目標時觸發 `Haptics.selection()`，重試／顯示全部／清除按鈕補齊 `Haptics.light()`。
- **`VetMap/Views/Map/ClinicRowView.swift`**：
  - 選中卡片展開「查看詳情」或急需三聯鍵（致電／導航／詳情）時補上 `.appReveal()`、`.appSnappyMotion` 與柔和主色陰影。
  - 距離文字加入 `.contentTransition(.numericText())`，所有快捷動作按鈕加入 `Haptics.light()`。
- **`VetMap/Views/Shared/ClinicFilterControls.swift`**：
  - `ClinicSearchField` 加入 `@FocusState` 聚焦高亮邊框、整列點擊聚焦與 `AppMotion.snappy` 清除按鈕過渡。
  - `ClinicFilterControls` 於切換營業狀態／地區篩選時觸發 `Haptics.selection()`，清除篩選使用 `AppMotion.snappy`。
  - `ClinicAvailabilityBadge` 與 `ClinicFilterChip` 加入 `.contentTransition(.symbolEffect(.replace))` 與狀態過渡動畫。
- **驗證**：`node --test scripts/*.test.mjs` **115/115 通過**；`VetMapTests` **138/138 通過（`TEST SUCCEEDED`）**。

## Round 3 — 診所列表、瀏覽模式、三院比較與離線緊急聯絡 (DONE — 2026-11-27)

- **`VetMap/Views/Clinics/ClinicListView.swift`**：
  - 首次載入改為 3 張 `ShimmerRow()` 骨架卡片（`.appReveal()`），取代單調的置中轉圈。
  - 瀏覽模式切換（列表／格覽／詳細）加入 `AppMotion.snappy`、`.contentTransition(.symbolEffect(.replace))` 與 `Haptics.selection()`；新增診所與長按比較加入觸覺反饋；`resultsSummary` 計數加入 `.contentTransition(.numericText())`。
  - `ClinicListRowView.swift` 完整保留捲動修復契約，未加入任何競爭拖曳手勢。
- **`VetMap/Views/Clinics/ClinicComparisonView.swift`**：
  - 比較卡片加入 `.appReveal()` 與列表 ID 過渡動畫，移除卡片時使用 `AppMotion.snappy` 與 `Haptics.light()`，空狀態平滑過渡。
  - 更新位置按鈕動態反映已取得位置狀態並附圖標切換動畫；直線距離加入 `.monospacedDigit()` 與 `.contentTransition(.numericText())`；`ClinicOperatingEvidence` 營業狀態圖標加入 `.symbolEffect(.replace)`。
- **`VetMap/Views/Clinics/EmergencyContactsView.swift`**：
  - 離線聯絡卡移除流程加入確認警報前的 `Haptics.warning()` 與確認移除時的 `Haptics.medium()` + `AppMotion.snappy`。
  - `ClinicDiscoveryShortcuts` 比較數（`0/3`）加入 `.contentTransition(.numericText())`；`ClinicDiscoveryDetailActions` 儲存成功轉為確認勾選圖標並觸發 `Haptics.success()`；`ClinicComparisonToggle` 改用單一 `Label` 切換圖標與文字（無身份跳變）並平滑顯示上限提示。
- **驗證**：`node --test scripts/*.test.mjs` **115/115 通過**；`VetMapTests` **138/138 通過（`TEST SUCCEEDED`）**。

## Round 4 — 診所詳情頁、評價列表與收費報價 (DONE — 2026-11-27)

- **`VetMap/Views/ClinicDetail/ClinicDetailView.swift`**：
  - 統一「查看全部評價」與「查看全部報價」導航按鈕為一致的 `AppTheme.surface` 圓角列＋`.buttonStyle(.appCard)`，並為評分／評價數／報價數加入 `.contentTransition(.numericText())` 與 `.appSnappyMotion`。
  - 致電、網站、路線、新增評價、回報營業資料與開啟地圖補齊 `Haptics.light()`；「回報營業資料」加入 `.symbolEffect(.replace)`；基本資料電話／地址支援 `.textSelection(.enabled)`。
  - 修正內嵌地圖 `Marker` 由舊版 `.teal` 統一為 Warm Clinical 主色 `AppTheme.primary`。
- **`VetMap/Views/Review/ReviewListView.swift`**：
  - 排序選擇加入 `Haptics.selection()` 與 `.appSnappyMotion(value: viewModel.sortOrder)`；評價總數加入 `.contentTransition(.numericText())`；改用共用 `EmptyStateView.noReviews`。
- **`VetMap/Views/Review/ReviewRowView.swift`**：
  - 「有用」按鈕加入 `Haptics.light()` 與 `.contentTransition(.numericText())`；星等圖標加入 `.symbolEffect(.replace)` 與 `AppMotion.snappy`；評價相片補齊 VoiceOver 標籤。
- **`VetMap/Views/Community/QuoteListView.swift`**：
  - 改用帶直接「分享第一筆報價」行動按鈕的 `EmptyStateView`，右上角新增按鈕補回 `Haptics.light()`，維持被封鎖／舉報內容立即消失（`.identity`）。
- **驗證**：`node --test scripts/*.test.mjs` **115/115 通過**；`VetMapTests` **138/138 通過（`TEST SUCCEEDED`）**。

## Round 5 — 社群提交表單（新增診所／評價／報價）(DONE — 2026-11-27)

- **`VetMap/Views/Community/AddClinicView.swift`**：
  - 加入防誤觸草稿保護（`.interactiveDismissDisabled` ＋ 有未提交內容時按取消彈出「放棄尚未提交的診所草稿？」確認框，空白表單則直接關閉）。
  - 修正價格等級 `$` 殘留 `.teal` 色為 `AppTheme.primary`，加入 `.contentTransition(.numericText())`、`Haptics.selection()` 及成功浮層圖標 `.symbolEffect(.bounce)`；驗證訊息、地址查找及提交狀態補齊 `.appReveal()` 與觸覺反饋。
- **`VetMap/Views/ClinicDetail/AddReviewView.swift`**：
  - 星級評分按鈕加入 `Haptics.selection()`、`.contentTransition(.symbolEffect(.replace))` 與 `AppMotion.snappy`，說明文字平滑切換。
  - 統一 `.scrollDismissesKeyboard(.immediately)`、`.interactiveDismissDisabled` 草稿保護與提交成功／失敗觸覺反饋。
- **`VetMap/Views/Community/AddQuoteView.swift`**：
  - 新增預估及實際金額即時無效數字提示（`.appReveal()`），並修正 `canSubmit` 防止無效實際金額被靜默忽略。
  - 統一 `.scrollDismissesKeyboard(.immediately)`、草稿保護確認框、`isNotTreated` 切換觸覺及提交結果觸覺。
- **驗證**：`node --test scripts/*.test.mjs` **115/115 通過**；`VetMapTests` **138/138 通過（`TEST SUCCEEDED`）**。

## Round 6 — 寵物護理主頁、檔案、就診記錄與家庭共享 (DONE — 2026-11-27)

- **`VetMap/Views/PetCare/PetCareHomeView.swift`**：
  - `PetProfileRow` 升級為帶主色底框的物種徽章及「已共享」膠囊標籤；`PetCareHomeView` 補上清單項目與載入過渡動畫，同時用 `.animation(nil, value: store.userID)` 確保登出／轉帳號時私人資料零延遲立即清除。
  - `PetProfileEditor` 補齊寵物名稱空白不可儲存防呆、`.scrollDismissesKeyboard(.immediately)`、出生日期展開 `.appReveal()`＋`AppMotion.snappy`、以及儲存成功／失敗與刪除確認的觸覺反饋；`PetCareMessageRow` 統一為 `AppTheme.warning`。
- **`VetMap/Views/PetCare/PetVisitsView.swift`**：
  - `PetVisitRow` 看診狀態升級為語意膠囊（計劃中／已完成）；`PetVisitEditor` 補齊看診原因空白不可儲存防呆、滾動收鍵盤與狀態選擇觸覺。
  - `PetVisitShareView` 隱私開關加入 `Haptics.selection()` 及摘要預覽即時過渡；`PetVisitDetailView` 刪除對話補回明確取消按鈕與分級觸覺。
- **`VetMap/Views/PetCare/PetCareSharingView.swift`**：
  - 保留切換帳號／撤銷權限時立即 `clearSessionAndDismiss()`。
  - 邀請碼區塊加入 `.appReveal()`、一鍵「複製邀請碼」與 `.symbolEffect(.replace)`「已複製」過渡，以及撤銷邀請碼二次確認防誤觸；`JoinPetCareSharingView` 加入預覽卡片 `.appReveal()` 與加入成功觸覺反饋。
- **驗證**：`node --test scripts/*.test.mjs` **115/115 通過**；`VetMapTests` **138/138 通過（`TEST SUCCEEDED`）**。

## Round 7 — 寵物開支、本地提醒與私人附件 (DONE — 2026-11-27)

- **`VetMap/Views/PetCare/PetExpensesView.swift`**：
  - 本月／本年預估與實付總額、待填項目計數及單筆金額加入 `.monospacedDigit()`、`.contentTransition(.numericText())` 與 `.appSnappyMotion`，數值變動不跳動。
  - `PetExpenseEditor` 補齊項目名稱與預估金額必填防呆、`.scrollDismissesKeyboard(.immediately)`、分類選擇觸覺、儲存／刪除確認觸覺及取消按鈕。
- **`VetMap/Views/PetCare/PetRemindersView.swift`**：
  - `PetReminderPermissionSection` 鈴鐺圖標加入 `.contentTransition(.symbolEffect(.replace))`；`PetReminderRow` 升級狀態為語意膠囊（待完成／已完成／已取消）並平滑顯示／隱藏操作按鈕。
  - `PetReminderEditor` 補齊提醒名稱防呆、滾動收鍵盤與重複規則觸覺；`PetReminderSnoozeView` 補齊 `.interactiveDismissDisabled` 與儲存觸覺；完成提醒觸發 `Haptics.success()`。
- **`VetMap/Views/PetAttachments/PetAttachmentsView.swift`**：
  - 補齊載入、處理中、附件增刪與錯誤橫幅的 `.appReveal()` 及 `.appMotion` 過渡，錯誤樣式統一為 `AppTheme.warning`，預覽、重新載入及刪除確認加入分級觸覺。
- **驗證**：`node --test scripts/*.test.mjs` **115/115 通過**；`VetMapTests` **138/138 通過（`TEST SUCCEEDED`）**。


## Round 8 — 即時訊息與診所聯絡名片 (DONE — 2026-11-27)
- `VetMap/Views/Chat/ChatListView.swift`:
  - `unreadOnly` 篩選切換加入 `.symbolEffect(.replace)` 與 `Haptics.selection()`；登入、顯示全部對話及重新載入按鈕加入 `Haptics.light()`。
  - 為 `unreadOnly`、`isUnread`、`isMuted` 與 `hasDraft` 狀態變化補上 `.appSnappyMotion`，草稿標記加入 `.appReveal()`，同時保留即時隱私清理（`conversationRowTransition` 保持 `removal: .identity` 及 `.animation(nil, value: moderation.blockedUserIDs)`）。
- `VetMap/Views/Chat/ChatThreadView.swift`:
  - 為靜音切換（`Haptics.selection()`）、診所選擇器／放棄重試／重試傳送（`Haptics.light()`）、封鎖確認／傳送或刪除異常（`Haptics.warning()`）與刪除訊息（`Haptics.medium()`）加上語意觸覺回饋。
  - 訊息清單加入 `.scrollDismissesKeyboard(.interactively)`；輸入欄新增 850+ 字數提示（`\(draft.count) / 1000`）、一按開啟診所聯絡名片快捷按鈕（`cross.case.fill`），以及傳送按鈕 `ProgressView()`／啟用色調之 `.appSnappyMotion`（保留 `.frame(width: 44, height: 44)` 及草稿安全守衛）。
- `VetMap/Views/Chat/ChatClinicPicker.swift`:
  - 以 3 行 `ShimmerRow()` 取代生硬轉輪，搜尋無結果時改用共用的 `EmptyStateView.noResults` 並保留一鍵重試。
  - 重新載入與選取診所加入 `Haptics.light()`，並於 `isLoading` 及 `filteredClinics.map(\.id)` 加上 `.appMotion`。
- 驗證：`node --test '/Users/sunnyyylai/Documents/VetMap/scripts/'*.test.mjs` 通過（115/115 pass，0 fail）；`VetMapTests` 於模擬器通過（138/138，`TEST SUCCEEDED`）。


## Round 9 — 服務與保險、個人主頁、支持開發、貢獻與引導 (DONE — 2026-11-27)
- `VetMap/Views/TabViews/ProductsTab.swift`:
  - 切換「服務 / 保險」分段時加入 `Haptics.selection()` 與 `.appSnappyMotion`；當目錄數量為 0 時隱藏標題上的 `(0)` 噪音。
  - 載入改用 3 行 `ShimmerRow()` 骨幹，錯誤與空狀態統一改用 `EmptyStateView`。
- `VetMap/Views/Products/ProductListView.swift` & `VetMap/Views/Products/ProductDetailView.swift`:
  - 統一搜尋提示為「搜尋寵物服務」，加入 `.scrollDismissesKeyboard(.interactively)`、下拉重新整理（`.refreshable`）、數量跳動 `.contentTransition(.numericText())`，以及搜尋／篩選無結果時的一鍵「清除篩選」按鈕。
  - 瀏覽模式切換加入 `.symbolEffect(.replace)` 與 `Haptics.selection()`；卡片連結與官方資料按鈕升級為 `.buttonStyle(.appCard)`，詳情標籤改為橫向可捲動避免截斷，並支援文字選取與外部連結箭頭提示。
- `VetMap/Views/Insurance/InsuranceListView.swift` & `VetMap/Views/Insurance/InsuranceDetailView.swift`:
  - 保險列表載入改用 `ShimmerRow()`、錯誤／空狀態改用 `EmptyStateView`，新增 `.refreshable` 與排序切換觸覺反饋；保費數字補齊 `.monospacedDigit()` 與 `.contentTransition(.numericText())`，列表及相似方案卡片改用 `.buttonStyle(.appCard)`。
  - 詳情頁保費方塊於 AX5 無障礙字體自動轉為垂直堆疊（`AnyLayout`），聯絡電話改為一鍵致電並支援選取文字，官網按鈕補上 `arrow.up.right` 與 `Haptics.light()`。
- `VetMap/Views/TabViews/ProfileTab.swift`:
  - 登出畫面包進 `ScrollView` 防止細螢幕／AX5 截斷；管理員待審計數補上 `.monospacedDigit()` 與 `.contentTransition(.numericText())`；「離線診所聯絡卡」、收藏刪除與登出加入語意 `Haptics`。
  - 「移除無法顯示的收藏」改用 `.confirmationDialog` 二次確認防誤觸；「支援與聯絡」頁加入一鍵複製支援電郵及「已複製」視覺／觸覺回饋；同時完整保留登出即時隱私清理及所有合約斷言。
- `VetMap/Views/Profile/SupportDeveloperView.swift` & `VetMap/Views/Profile/AccountSettingsView.swift`:
  - 「支持開發」載入改用 2 行 `ShimmerRow()`，為購買點擊、成功（`Haptics.success()`）與錯誤（`Haptics.warning()`）補齊觸覺與 `.appSnappyMotion`。
  - 「永久刪除帳戶」輸入「刪除」後即時顯示綠色勾選確認（受 `appReduceMotion` 保護）並觸發 `Haptics.selection()`，高風險點擊與錯誤提示加入 `Haptics.warning()`。
- `VetMap/Views/Shared/OnboardingView.swift` & `VetMap/Views/Profile/MyContributionsView.swift`:
  - 引導頁切換頁面與指示點補上 `Haptics.selection()` 與 `AppMotion.snappy`，「開始使用」採用 `.buttonStyle(.appCard)` 與 `Haptics.medium()`（完整保留多語系合約鍵）。
  - 投稿記錄載入／錯誤／空狀態改用 `ShimmerRow()` 與 `EmptyStateView`，為 `MyContributionRow` 與詳情加入語意狀態標籤膠囊、`.monospacedDigit()` 日期，以及參考編號一鍵複製按鈕。
- 驗證：`node --test '/Users/sunnyyylai/Documents/VetMap/scripts/'*.test.mjs` 通過（115/115 pass，0 fail）；`VetMapTests` 於模擬器通過（138/138，`TEST SUCCEEDED`）。


## Round 10 — 全域一致性、深淺色／AX5 終檢與管理後台潤飾 (DONE — 2026-11-27)
- `VetMap/Views/Admin/AdminPortalView.swift`:
  - 共用 `moderationErrorSection` 與 `.refreshable` 覆蓋全部審核隊列（`AdminClinicManageView`、`AdminPendingClinicsView`、`AdminPendingReviewsView`、`AdminPendingQuotesView`、`AdminReportsView`），操作異常時即時以 `Haptics.warning()` 提示並顯示一致錯誤橫幅。
  - `AdminClinicManageView` 下架診所加入 `.confirmationDialog` 二次確認防誤觸，載入與空狀態改用 `ShimmerRow()` 及 `EmptyStateView.noResults`，置頂／下架狀態變化加入 `.appSnappyMotion`，並加上 `.scrollDismissesKeyboard(.interactively)`。
  - 待審核列表、計數徽章、評分及報價金額補齊 `.monospacedDigit()` 與 `.appSnappyMotion`。
- `VetMap/Views/Admin/ClinicMaintenanceView.swift`:
  - 維護清單載入改用 `ShimmerRow()`、空狀態改用 `EmptyStateView`（搜尋有條件時提供一鍵「清除搜尋」），切換狀態加入 `Haptics.selection()`、`.monospacedDigit()` 計數與 `.appSnappyMotion`。
  - `ClinicMaintenanceDetailView` 為核實草稿／日期加入 `.monospacedDigit()`、`.textSelection(.enabled)` 及觸覺回饋；`ClinicMaintenanceDraftEditor` 加入未儲存變更偵測、`hasUnsavedChanges` 防誤關保護及「放棄更改」確認對話框。
- 全域一致性及無障礙終檢（`VetMap/Views/Profile/PremiumView.swift` 及全域 `grep` 核實）：
  - 確認除 `OrganicTexture.swift` 定義檔外，所有可捲動視圖無 `.pressScale()` 或 `DragGesture`；無非語意硬編碼黑／白字色風險；為 `PremiumView` 皇冠圖示 `.symbolEffect(.bounce)` 補齊 `@Environment(\.appReduceMotion)` 保護，使全域 `.symbolEffect` 均尊重系統「減少動態效果」。
- 同步更新 `/Users/sunnyyylai/Documents/ObsidianVault/Projects/VetMap.md` 記錄 10 輪 UX 及動效優化完成摘要。
- 驗證：`node --test '/Users/sunnyyylai/Documents/VetMap/scripts/'*.test.mjs` 通過（115/115 pass，0 fail）；`VetMapTests` 於模擬器通過（138/138，`TEST SUCCEEDED`）。
