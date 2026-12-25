# 最後真機部署 → ASC → 香港商店：精確對應

更新：2026-11-07 23:34 HKT。

## 結論

使用者已確認最後一次部署到手機的版本可以正常上下捲動，並明確免除重新連線、部署及重測。本次接受這項用戶驗收，不再以手機 unavailable 作為送審阻礙。

已從實際歷史工具執行紀錄找到：最後一次成功安裝是 **1.2.1（56）**。該安裝來源的同一 archive 已匯出 App Store IPA、成功上傳，並於 10 月 27 日送審及上架。2026-11-07T15:33:46Z 的即時 ASC 及香港 Apple Lookup 再次確認相同版本／build。

因此不是僅以版本號推測：已串連安裝命令、安裝後讀回、export 的 archive 路徑、upload delivery UUID、ASC 綁定 build 及公開香港版本。沒有另一個「最後真機部署包」需要重送。本輪沒有重新部署、構建或提交一個重複版本。

## 證據鏈

| 環節 | 實際證據 |
|---|---|
| 最後成功安裝 | 2026-10-25T18:03:13.925Z（香港 10 月 26 日 02:03），devicectl 成功安裝，bundle ID com.vetmap.app |
| 安裝來源 | `/private/tmp/vetmap-iap-1_2_1-20261025-build/VetMap-1.2.1-56.xcarchive/Products/Applications/VetMap.app` |
| 安裝後獨立讀回 | 2026-10-25T18:03:26.751Z：VetMap、com.vetmap.app、Version 1.2.1、Bundle Version 56 |
| App Store 匯出 | 2026-10-25T07:02:00.516Z，從同一個 `VetMap-1.2.1-56.xcarchive` 匯出至 `AppStoreExport`，EXPORT SUCCEEDED |
| 上傳 | 2026-10-25T07:06:08.534Z，`AppStoreExport/VetMap.ipa`，UPLOAD SUCCEEDED；24,812,398 bytes；delivery UUID `8398a2fd-e536-4676-bbd6-b50ebc35b7bb` |
| ASC build | ID `8398a2fd-e536-4676-bbd6-b50ebc35b7bb`、版本 56、VALID |
| ASC 版本綁定 | 1.2.1／`65d5b97c-fba6-439d-9a14-53472ebad5dd` 綁定上述 build ID；READY_FOR_SALE／READY_FOR_DISTRIBUTION |
| 審核提交 | `ca32a022-677a-49e6-85fc-d9d7caccac69`，2026-10-27T07:29:37.74Z 提交；現為 COMPLETE，四個 items 全部 APPROVED |
| 香港公開商店 | Apple Lookup 回傳 1.2.1，currentVersionReleaseDate 2026-10-27T08:31:08Z（香港 16:31） |

安裝與 App Store 分發的簽署方式不同；本結論是**同一 archive 來源**，不是聲稱重簽署前後 IPA 全部 bytes 相同。

## 原始紀錄位置

- 安裝命令及讀回：`/Users/sunnyyylai/.codex/sessions/2026/10/25/rollout-2026-10-25T14-52-42-01a171d5-3bdb-74b2-8708-d2e6251fb615.jsonl.zst`；已直接解壓讀取工具執行結果，而非只採用代理總結。
- 匯出／上傳：本對話原始工作紀錄中 2026-10-25T07:02–07:06 的 CommandExecution 結果。
- [香港 App Store](https://apps.apple.com/hk/app/id6777361219)。
- [香港 Apple Lookup](https://itunes.apple.com/lookup?id=6777361219&country=hk)。

## 範圍與尚未證明事項

- 用戶確認的正常捲動驗收已接受；沒有重裝、重測或操作手機。
- 本輪只做歷史來源追溯及即時 GET／公開讀取，沒有修改 ASC 或公開發布設定。
- 沒有修改程式碼、版本號、Firebase 或未提交的新功能。
- 未取得朋友的實際安裝版本或系統版本，不能宣稱朋友一定未更新，亦不能宣稱已修復其裝置的捲動問題。
- 本文件取代 `2026-11-07-scroll-fix-submission-audit.md` 中「等待手機連線才能繼續」的早期結論。先前將重新連線當作必要條件已撤銷。
