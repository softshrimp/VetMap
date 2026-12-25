# VetMap 香港診所資料核實與 v4 營業時間續期收據（2026-11-27）

狀態：**已獲用戶明確授權寫入 Production (`vetmap-app`)，並已完成獨立公開讀回驗證。**

## 1. 執行摘要

- Migration ID：`hk-clinic-hours-v4-2026-11-27`
- 清單檔案：`catalog/hk_clinic_reconciliation_v4.json`
- 執行腳本：`scripts/apply_hk_clinic_reconciliation_v4.mjs`（測試：`scripts/apply_hk_clinic_reconciliation_v4.test.mjs`）
- 生效驗證時間：`2026-11-27T00:00:00+08:00` → **`2027-02-25T00:00:00+08:00`**（90 日，符合 `VetClinic.swift` 100 日上限）
- 下次到期前 14 日覆核提醒：**2027-02-11**
- 異動前原子備份（mode `0600`）：
  - 檔案：`build/backups/firestore-before-hk-clinic-reconciliation-v4-2026-11-26T20-10-07.257Z.json`
  - SHA-256：`a6c87981a3c0404a01e0b1adfa2ed139c98480307a49bfcc2b43b30b47588b3a`

## 2. Production 變更內容（共 31 份診所文件，單次 `:commit` 原子寫入）

### A. 結業下架（保留文件與歷史關聯，移出公開 `approved` 查詢）
- `clinic-hk-vetmap-vet-019`（星寵動物醫院）：`status: "approved"` → `"closed"`，`closedAt: 2026-10-23T19:00:00+08:00`，來源 `https://zodiacvet.com/zh/`。

### B. P0/P1 聯絡、地址、座標修正（座標經香港政府地理資訊系統 ALS 核實）
- `hk-69dceac485c5cd6a0637`（萊奧動物醫療中心 LEAO）：電話 `25925376` → `2393 3381`；地址補全為 `香港九龍油麻地上海街375號地下5-7號舖`；座標更新為 `22.31351, 114.16911`；並補齊 24 小時營業資料。
- `hk-69dcead9f1da3469d949`（東區動物醫院）：門牌 `256號` → `香港筲箕灣筲箕灣道260號地下`；座標更新為 `22.28, 114.22523`；並續期 24 小時營業資料。
- `clinic-hk-vetmap-vet-095`（Harvest HVSEH）：於 `serviceNote` 明示急症入口（萬匯廣場2座地下2號舖）、急症專線 `3102 8528` 及專科預約（9樓、`3426 3500`）。

### C. 營業時間續期與更新（共 30 間，11/30 後維持有效）
- **24 小時診所（13 間）**：Harvest HVSEH、VEC、VSH 九龍、AMAH、城大動物醫療中心、N24、AMC 何文田、東區動物醫院、Pets Central 旺角、LEAO 萊奧、康迪亞獸醫、珍寵東九龍動物醫院、方舟動物醫院。
- **有條件夜間服務＋常規時段（1 間）**：SPCA 灣仔總部（`is24Hours: false`、`offersNightService: true`，普通門診 08:50–17:30，非辦公時間須先致電 `2711 1000` 分流）。
- **常規預約／時段診所（16 間）**：將軍澳獸醫中心（Creature Comforts）、Southside Vets、Trinity Vets、長康、港島獸醫診所、灣仔動物醫院、沙田動物醫院、NPV 非牟利（`npv29`）、西九龍（Peticare `kwah`）、港島西（Peticare `wlah`）、銅鑼灣（Pet Space）、西灣河（Pet Space）、黃大仙區（Pet Space）、西貢獸醫醫院（Pet Space）、西沙路（Pet Space）、東涌（Pet Space）。

## 3. 暫緩項目（Holds，維持原狀未改動）

1. `clinic-hk-vetmap-vet-117`（維多利24小時寵物醫院）：官網同時存在 24h 與 07:00–21:00／預約制衝突。
2. `clinic-hk-vetmap-vet-141`（將軍澳動物醫院 / Pets Central TKO）：官網分院頁與頁尾地址衝突。
3. `clinic-hk-vetmap-vet-067`（九龍動物醫院）：官網於 2026-11-27 回傳 HTTP 530 Cloudflare Tunnel 錯誤。
4. `clinic-hk-vetmap-vet-076`（勝利動物醫院）：官網於 2026-11-27 無法連線。

## 4. 獨立公開讀回驗證（2026-11-27）

- 匿名 `status == "approved"` 公開查詢筆數：**179**（178 間活躍香港診所＋1 間 demo；星寵已從公開列表移除）。
- 權威讀回 `clinic-hk-vetmap-vet-019`：文件完整保留，`status == "closed"`、`closedAt == 2026-10-23T11:00:00Z`。
- 以 **2026-12-01**（11/30 到期線之後）驗證公開有效營業時間筆數：**30**（13 間 24 小時＋1 間有條件夜診＋16 間常規時段），到期日均為 `2027-02-24T16:00:00Z`（`2027-02-25T00:00:00+08:00`）。
- LEAO、東區、Harvest 的公開讀回欄位與上述核實值完全一致。
