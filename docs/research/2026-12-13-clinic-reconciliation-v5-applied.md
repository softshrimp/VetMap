# 香港診所目錄及圖釘更新 v5｜2026-12-13

已寫入 vetmap-app 正式 Firestore。匿名查詢於 16:05:13 HKT 讀回 202 筆 approved（包括 1 筆示範；以下數字不計示範）。不代表每間已致電證實營運，亦不是全港診所總數。

| 指標 | 原有 | 最終 |
|---|---:|---:|
| 公開診所／服務點 | 178 | 201 |
| 符合 App 香港座標條件 | 160 | 200 |
| 未能定位 | 18 | 1 |
| 不重複座標 | 157 | 196 |
| 有效時段 | 30 | 55 |
| 有效 24 小時服務 | 13 | 19 |

## 核實範圍

- 24 個公開補錄：新界北 NTN、護寵 PVH、可愛、PEC、長沙灣 Pets R Us、藍澳、皇家、VetiVa、Pets Central 西貢／北角／珀麗灣流動診所、The Pet Vet、澄嶼、俊康、新港城、南區動物診所（香港仔）、Pet Space 將軍澳，以及愛協長洲、錦綉、坑口、九龍、梅窩、西貢、青衣。這些是新收錄點，並非全部最近開業。南區、俊康、新港城只有漁護署名單作基本資料來源，未確認在營時段。皇家時間互相矛盾，不列 24 小時。
- 原有 18 筆缺座標：16 筆已填回；包括康迪亞、方舟、N24。葵涌動物診所 041 的電話屬跑馬地 037，舖位是豐盈急症室 095，原始名單中英欄錯配；改為 needs_review，保留原文件，不宣稱結業。梅窩太陽動物醫務所 147 仍可在列表搜尋：漁護署及地政總署麻布村31號與同名 Google 商戶標記相距約 325 米，先向診所核對入口，未填位置。
- 修正旺角動物診所、聯邦、白石角電話；西貢仁愛 2 號舖與 Pets Central 8 號舖不同。沙咀道 186 號改用友聯樓，非遊樂場。Pets Central 將軍澳改到唐賢街 29 號藍塘滙 3A，Pet Space 愉景灣改到愉景廣場 G51A，香港獸醫中心寵生堂改到元朗鳳琴街 22 號。鴨寮街 22 號現有招牌及同號聯絡資料改為南十字，保留舊 ID；不推論公司承繼。以上不改用戶評論或報價。
- 25 筆補充或更新時段，有效至 2027-03-13 15:48 HKT。新增 24 小時標記：專一、可愛、PEC、VetiVa、Pets Central 北角和西貢；急症不等於專科全日應診。愛協使用診症時間，不採用零售時間，保留有公布的午休；固定每週結構無法處理個別節日或臨時停診。
- [星寵](https://zodiacvet.com/zh/) 在 v4 已關閉，本次確認沒有重現。[NPV 北角停診聲明](https://www.npv.org.hk/%E9%9D%9E%E7%89%9F%E5%88%A9%E7%8D%B8%E9%86%AB%E6%9C%8D%E5%8B%99%E5%8D%94%E6%9C%83%E5%9A%B4%E6%AD%A3%E8%81%B2%E6%98%8E%EF%BC%9A%E5%B0%B1%E5%80%8B%E5%88%A5%E8%A8%BA%E6%89%80%E4%BA%8B%E5%AE%9C%E6%BE%84/) 優先於仍列北角的舊分店頁；北角紀錄已 suspended，不影響太子。地址現有寵伴的線索仍欠診所官方佐證。第三方 [PetWell](https://petwellhk.com/clinics/) 提示選擇獸醫診所 021 停業，但漁護署仍列出，未取得正式公告，未擅自關閉。新墟遷址、仁心改名同樣需一手確認。其餘 146 筆不以過期或臆測時段判斷營業中。
- 4 組座標相同：楓樹珍禽異獸／楓樹獸醫、海寧／黃大仙區、朗晴／樊展霆、聯邦／俊康。同幢或不同樓層、舖位；無任意平移圖釘。地圖縮放、重疊及篩選仍可影響可見圖釘數。未修改 App、未做手機或 UI 測試。

## 來源及驗證

逐筆查詢字串、原值、來源及時段見 [v5 清單](../../catalog/hk_clinic_reconciliation_v5.json)。地點以[政府地址查詢服務](https://data.gov.hk/en-data/dataset/hk-dpo-als_01-als)、[地理資訊地圖](https://www.map.gov.hk/)、[地政總署坐標轉換](https://data.gov.hk/en-data/dataset/hk-landsd-openmap-coordinates-transformation-api)或院方地圖標記核對。樓宇座標不等於診室入口。基本資料交叉比對[漁護署自願名單](https://www.pets.gov.hk/tc_chi/animal_health_and_welfare/vet_clinics_list.html)、[愛協](https://www.spca.org.hk/zh-hant/vet-services/)、[Pet Space](https://petspace.group/zh_hk/our-clinics/)、[Pets Central](https://pets-central.com/en/AboutUs/Hospitals)及各診所網站。並未將第三方名單當作可直接匯入的數據庫。

- 16:02:57.074728 HKT：50 份有前置條件的寫入（25 新建、25 原有指定欄位）；原寫入 SHA-256 cb439c4ea8c66729dce22a637a42464f414a8902aade42719cc1a6c65022fc97。備份 build/backups/before-hk-clinics-v5-2026-12-13-1797148976677.json，SHA-256 9f9f964d2194ece5e1e9eaf137e7e703a087b03bdc4fe8bbc6ea529cbd18d0b5。
- 16:03:47.118516 HKT：發現 NPV 聲明後以 updateTime 限定單筆撤下北角（約 50 秒曾在 approved）。備份 build/backups/v5-before-npv-hold-1797149026986.json，SHA-256 a9bc9519fa94c184cc0446a9db2ef3ba2901f73c5bc033233839c009eede9cfd。最終清單及防重跑測試已包含此更正，不可重放首次請求。兩次都沒有刪除文件。
- 帶權限讀回比對所有目標，重跑預演 0 writes。node --test scripts/apply_hk_clinic_reconciliation_v{4,5}.test.mjs 共 8/8 通過。
- node scripts/audit_hk_clinic_reconciliation_v5.mjs --swift-snapshot：匿名重讀逐欄核對 48 筆公開目標及 3 筆不公開記錄；以當前 repo 的 VetClinic、ClinicCoordinate、ClinicSearchFilter 解碼 201 筆，模擬香港 12 月 14 日 00:00，只返回 19 個可定位 24 小時點，另 11 項時間邊界檢查通過。這是資料模型驗證，不代表實機畫面。快照數字及日期只適用於本次；舊版 v1/v2/v4 為歷史遷移，不可拿來覆蓋現況。
