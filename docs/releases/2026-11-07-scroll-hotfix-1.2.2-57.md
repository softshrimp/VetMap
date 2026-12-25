# VetMap 1.2.2 (57) — 詳細卡片捲動修復

狀態：**1.2.2（57）已送審，ASC 獨立讀回 WAITING_FOR_REVIEW；維持手動發布。**

## 問題與範圍

用戶提供的商店版截圖是 clinicViewMode = detail：這個模式使用 ClinicListRowView，另外兩種使用 ClinicSlimRow／ClinicGridCard。只有 ClinicListRowView 使用 pressScale()，該 modifier 在 Button label 上安裝 DragGesture(minimumDistance: 0)，會競爭外層 ScrollView 的垂直拖曳。

修復只移除卡片上的 pressScale()，保留外層原生 Button／plain style 的點按開啟詳情、卡片資料與版面。未變更 slim／grid 模式，未做 SwiftUI 結構重構。

## 來源與安裝包

- 基礎：最後部署版本 1.2.1 (56) 的原始碼快照 0c2bfca089a0e07b80b83cdf1aabe6a4432608ca。
- 獨立工作目錄：/private/tmp/vetmap-scroll-release-20261107。
- 修復 commit：8f696f16d98bcdb8daa08fbbacfc418223abec99（本機；未 push／觸發雲端 CI）。
- App 程式碼差異只有 ClinicListRowView.swift；另有版本號 1.2.2／57、四項 Node 回歸檢查及本說明。
- 主工作目錄相同卡片修正及回歸檢查已同步；保留全部既有 dirty／untracked 內容。
- Xcode：/Applications/Xcode.app，27.0 (27A266a)。
- IPA：build/scroll-hotfix-1.2.2-57/VetMap.ipa。
- IPA SHA-256：6fe553a15672f24ac2edc1da0d1667d606b1f1bdab8195acac9aea06fd81de58。
- Source bundle：build/scroll-hotfix-1.2.2-57/VetMap-scroll-1.2.2-57.bundle；它需要原有 0c2bfca 基礎 bundle。
- Signed archive：build/scroll-hotfix-1.2.2-57/VetMap-1.2.2-57.xcarchive。

## 驗證證據

- 新增 source-contract 回歸檢查：4/4 通過（非 runtime／UI 測試）。
- Swift frontend parse：通過。
- project.pbxproj plist 檢查：通過；8 組 configuration 的版本／build 一致。
- 本機 archive：成功。第一次隔離構建因缺 Git 忽略的 GoogleService-Info.plist 失敗；補回既有 production config 後重試成功，兩次記錄均保留。
- 編譯進 archive 的 Firebase project：vetmap-app；bundle ID：com.vetmap.app。沒有切換或中斷真實後端。
- Archive codesign --verify --deep --strict：通過。
- App Store export：成功。
- 匯出 IPA：1.2.2／57、com.vetmap.app、minimum OS 17.0、ITSAppUsesNonExemptEncryption false。
- Apple altool validate：VERIFY SUCCEEDED with no errors。
- App Icon／IAPService／Firestore rules／Storage rules 相對基礎無差異。

## 完整 Node 測試的既有失敗

修復版 119 tests：109 pass、10 fail。未修改的 1.2.1 基礎另外匯出並重跑：115 tests，105 pass、同樣 10 fail；失敗名稱集合完全一致。新增四項全部通過。

其中九項舊 availability 測試因 v1／v2 fixture 已過期而被 stale guard 拒絕；另一項仍硬編碼要求 MARKETING_VERSION = 1.2，基礎 1.2.1 本身也不符合。這些是既有資料時效／測試版本假設，不能宣稱全套綠燈，也未在本次捲動 hotfix 中偷偷延長診所資料 expiry 或改變 production 資料。

## 用戶限制與未執行

用戶明確表示手機不在電腦旁，已自行驗收此前正常版本，不需要重新連線、部署或重測。本輪沒有手機操作、安裝、購買或新的真機驗收；本次手勢修正未宣稱經真機重測。亦沒有使用 Xcode Cloud／其他雲端構建。

## ASC 準備

- 新版本 ID：35fe7b88-9576-45c7-a025-41060df9dc3e。
- 版本：1.2.2，releaseType MANUAL。
- 更新說明 zh-Hant：修正診所「詳細」顯示模式中，從診所卡片上下滑動時可能無法捲動的問題。
- 更新說明 en-GB：Fixed an issue where swiping on a clinic card could prevent vertical scrolling in the detailed clinic view.
- 既有兩個 locale 的 iPhone／iPad 共 12 張已批准截圖繼承，全部 COMPLETE；沒有製作或替換新截圖。
- 審核聯絡／demo 帳戶資料繼承保留，不在本報告記錄憑據。
- 原有三個已批准 IAP、價錢、Content Rights 與 App Privacy 不變。
- 本輪送審授權沿用用戶此前要求「幫我送審最新版本」，並依最新截圖完成限定 bug 修復；不自動公開發布。

## 最終 ASC 讀回

- 2026-11-07 23:57 HKT：UPLOAD SUCCEEDED with no errors。
- 上傳 delivery UUID：ea4c4c2e-4e59-4c50-a01e-8d2980420dd3，24,808,079 bytes。
- 首次 builds 查詢尚未出現 57；這是處理中，不重複上傳，亦不將 upload success 當作送審成功。
- Build 57 已 VALID，精確 ID 為 ea4c4c2e-4e59-4c50-a01e-8d2980420dd3；已綁定到版本 35fe7b88-9576-45c7-a025-41060df9dc3e。
- 2026-11-08 00:03:33 HKT 提交；submission ID 為 dc1a259a-ce1f-4153-8dea-fe4eebd7c667。
- 2026-11-07T16:03:36.337Z 獨立 GET 讀回：submission 及 appStoreVersion 均 WAITING_FOR_REVIEW，releaseType MANUAL，版本綁定同一個 build ID。
- Review submission 只有一個 1.2.2 app-version item，已從 parent items relationship 獨立確認版本 ID；原有三個 IAP 已批准，沒有重複送出。
- 機讀正式收據：2026-11-08-scroll-1.2.2-57-submitted.json。沒有正式公開發布，亦未重裝或重測真機。

