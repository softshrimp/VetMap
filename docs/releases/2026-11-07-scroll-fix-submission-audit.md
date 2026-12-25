# VetMap 最新版本送審核對 — 2026-11-07

狀態：**未新增送審，等待辨識「上下捲動已修正」的實際版本及可用裝置證據。**

## 本次請求

使用者要求提交最新版本；其後補充，朋友使用的版本無法上下捲動，而正確最新版本已可正常上下捲動。因此不能只按 ASC 版本號判定交付完成。

## 即時 ASC／香港商店查核

- App：6777361219，bundle ID `com.vetmap.app`。
- ASC 最新版本：1.2.1，版本 ID `65d5b97c-fba6-439d-9a14-53472ebad5dd`。
- 已綁定 build：56，build ID `8398a2fd-e536-4676-bbd6-b50ebc35b7bb`。
- ASC：`READY_FOR_SALE`／`READY_FOR_DISTRIBUTION`，可下載。
- 最新上載日期：2026-10-25T00:07:00-07:00；按上載日期倒序查詢，沒有更新的已上載 build。
- 版本清單共 1.0、1.1、1.2、1.2.1，均為可發售；未見可編輯新版本草稿。
- 上次 submission：`ca32a022-677a-49e6-85fc-d9d7caccac69`，2026-10-27T07:29:37.74Z 提交，現為 COMPLETE，四個 submission items 全部 APPROVED。
- 三個一次性支持內購（drink／handcrafted_drink／meal）現均 APPROVED。
- 香港 Apple Lookup 即時查詢：版本 1.2.1，發布時間 2026-10-27T08:31:08Z（香港時間 10 月 27 日 16:31）。
- [香港 App Store 頁](https://apps.apple.com/hk/app/id6777361219)；[香港 Apple Lookup](https://itunes.apple.com/lookup?id=6777361219&country=hk)。
- 查核使用 GET／公開 Lookup，未修改 ASC、版本、build 關聯、內購或發布設定。

以上只能證明 56 已上架，**不能證明使用者所指的捲動修正已包含其中**。朋友的具體版本號／頁面／系統版本仍未知，不推斷為快取或未更新問題。

## 程式碼／工具鏈

- 工作目錄：`/Users/sunnyyylai/Documents/VetMap`，已有大量與本輪無關的未提交改動，均保留。
- 目前本機 pbxproj 為 1.2／13，與已上架 1.2.1／56 不一致，不能直接執行既有 archive 腳本。
- 正式 Xcode：`/Applications/Xcode.app`，實測 Xcode 27.0（27A266a）。
- 磁碟查核約餘 7.9 GiB；未清除任何安裝包、archive 或用戶資料，未開始新 App build／archive。
- 已從 `build/VetMap-IAP-1.2.1-20261025.bundle` 取出關聯原始碼快照 commit `0c2bfca089a0e07b80b83cdf1aabe6a4432608ca`，建立乾淨臨時工作副本 `/private/tmp/vetmap-scroll-release-20261107`，分支 `release/scroll-hotfix`。這是來源調查副本，並非新安裝包／二進位驗證。
- 快照的 `OrganicTexture.swift` 使用 `DragGesture(minimumDistance: 0)` 作卡片按壓效果；目前工作目錄的版本亦保留這個手勢，但改用 GestureState。它是捲動競爭的待查線索，**未重現前不宣稱已找到根因或已修復**。
- 沒有改動 Swift 原始碼、簽署、entitlements、Firebase 或正式資料庫。

## 裝置核對與待完成

- Xcode 即時發現「是條小狗」（iPhone 16）狀態為 unavailable。
- 已沿用 PUA 現有配置嘗試一次啟動，job `6503d3aec97e4db6b9289872607e670e` 失敗，未取得 READY，沒有執行手機操作或擷取手機畫面。
- 已請使用者以 USB 連接並解鎖，及指出無法上下捲動的具體頁面；等待實際回覆，不把已提出問題當成完成。
- 下一步先讀取「正常版本」的實際版本號／build，定位對應修正及來源；以相同頁面做上下捲動驗收，再準備新版本／新 build。
- 若須額外修正，僅納入已確認的捲動修正，不能把未驗收的新功能一併帶入 hotfix。
- 驗收、archive／export、上傳 VALID、綁定新 build、送審及發布各自記錄。送審維持手動發布，不自動公開發布。

## 路由／限制

本輪 Sol Advisor 路由為 solo。主模型資訊為 gpt-6.1-sol；runtime helper 未能核實推理檔位，故未啟用子代理或聲稱 routing 已完整核實。裝置內建驗收工具未提供，改按已讀取的 iPhone Use 流程查核現有通道，但裝置尚未連線。沒有將靜態檢查當成真機驗收，亦沒有將既有 APPROVED 說成本輪新送審成功。

