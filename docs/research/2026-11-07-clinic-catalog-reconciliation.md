# 香港診所庫：平台／網友報料與官方資料交叉核實

核實日期：2026-11-07（香港時間）。狀態：**研究及更新建議，未寫入 production**。

本輪是針對結業、急症、錯誤聯絡資料及漏收錄的優先審計，並非已逐間重新認證全港所有診所。沒有修改 App、提交審批、發訊息給第三方，亦沒有複製其他平台的整個資料庫或描述文案。

## 1. 已找到用戶所指 Threads／網頁

- 作者：[@bryanlllau，2026-10-24 的更新帖](https://www.threads.com/@bryanlllau/post/De3Hu5OknaA)。
- 網頁：[獸醫圖 · VetMap HK](https://vetmap-hk.lovable.app/)。本輪實際開啟網頁及 Threads 留言，不只是搜尋摘要。
- [bbbao148 報告星寵結業](https://www.threads.com/@bbbao148/post/De3MwiTGo9-)；[作者回覆已更新](https://www.threads.com/@bryanlllau/post/De3QBgjkuto)。現已用星寵官方公告獨立核實。
- [sweetboopbetty 建議加入南十字](https://www.threads.com/@sweetboopbetty/post/De3ewOzIyZ5)；[作者回覆跟進](https://www.threads.com/@bryanlllau/post/De3fd-CEriK)。本庫有同址同電話的舊名稱，需要實體關係核實，而非直接新增。
- 另一組線索：[HK24VET，2026-04-12](https://www.threads.com/@hk24vet/post/DXBHsIVEkAA)。留言涉及 [LEAO／Pets Central 西貢／仁心是否 24 小時](https://www.threads.com/@chocob_fanny/post/DXBLtJ6EUwz)、[珍寵觀塘](https://www.threads.com/@shindofong/post/DXBlh5lGjYv)、[VetiVa](https://www.threads.com/@dogsky501/post/DXCD-CPGFNS)。

重要：四月的留言不是十一月營業狀態的證明。LEAO 及 Pets Central 西貢現時官方資料已寫明 24 小時，不能直接套用舊留言。

VetMap HK 網站頁尾限制整站擷取及作為其他產品資料來源。本輪只把可見名稱／報料當查核線索；下列擬更新事實均另列官方來源，不匯入其資料集、座標或文案。

## 2. 本方 production 即時基線

公開 Firestore 讀取完成：**2026-11-07 01:17:09 HKT**（2026-11-06T17:17:09.278Z）。

方法：沿用 `scripts/audit_firestore_public.mjs` 的公開讀取模式，對 `vetmap-app` 呼叫 Firestore `documents:runQuery`，查詢 `clinics`、`status == approved`、上限 1000；僅讀取公開已批准資料。排除 demo 後，179 筆的 `id/name/address/phone` 與 `catalog/hk_clinics_v1.json` 逐筆一致。不涵蓋私人、待批或未公開條目；查詢未做任何寫入。原始結果在本次工作紀錄，沒有另存完整 production 快照。

| 項目 | 本次實測 |
|---|---:|
| 公開 approved 文件 | 180（179 真實香港條目＋1 demo） |
| 有電話／地址 | 179／179 |
| 有座標／缺座標 | 161／18 |
| 有已儲存營業資料 | 33／179 |
| 營業資料仍在核實期限內 | 18／179 |
| 營業資料已過期 | 15／33 |
| 完全沒有營業資料 | 146／179 |
| 已儲存 24 小時標記 | 14 |
| 24 小時標記仍在核實期限內 | 3 |

33 筆營業資料有各自來源；179 筆基本資料的來源是已獲授權的 VetMap 香港診所庫，但沒有逐間直接 `sourceURL`。這是可追溯性不足，不表示原資料未獲授權。

基礎資料的 7 月 `verifiedAt` 是遷移紀錄，不能當成今日重新查核。v1 的 11 筆 hours 於 10 月 28 日過期，v2 的 4 筆於 10 月 31 日過期；v3 的 18 筆到 11 月 30 日。檔名含 `pending` 不代表未套用，以上以 live 資料為準。

程式 `VetMap/Models/VetClinic.swift` 會拒用過期 availability，`VetMap/ViewModels/MapViewModel.swift` 的急需模式依賴 `isOpen`。因此現有 14 筆 24 小時資料中有 11 筆因驗證到期不能提供「營業中」判定。**這不是香港只剩 3 間 24 小時診所，也不能以盲目延長 expiry 解決。**這是資料及程式條件的審計，並非本輪真機觀察。

## 3. 平台數量只能參考，不能直接相減

| 來源 | 本輪可見數字／限制 |
|---|---|
| 本方 VetMap production | 179 真實已批准條目；當中仍含已結業或待釐清的實體，因此不是 179 間已確認營運中的診所 |
| [VetMap HK](https://vetmap-hk.lovable.app/) | 網頁顯示 201 間、189 間有已核實時間；港島 44、九龍 60、新界 97。這是對方頁面聲稱，未逐筆獨立驗證 |
| [VetNearby](https://www.vetnearby.com.hk/zh/about) | 自述 194 間（183 AFCD＋11 補錄）；地圖標示更新 10 月 30 日，但仍列星寵及部分舊地址，不能整批視為最新 |
| [AFCD 診所名單](https://www.pets.gov.hk/english/animal_health_and_welfare/vet_clinics_list.html) | 自願登錄，官方明言不涵蓋全港所有診所；PDF 檔名含 20260408，頁腳仍為 20/08/2025，不等於逐筆最近核實日期 |
| [VSB 名冊](https://www.vsbhk.hk/english/vsro/vsro.html) | 登記獸醫個人，不是完整診所營運名冊 |

不應以「201−179＝22 間漏收錄」推算完整度；分院、部門、舊址、改名與結業的計數方式不同。

## 4. 優先修正：已取得官方支持

| 優先／現有 ID | 發現與建議 | 官方來源 |
|---|---|---|
| P0 `clinic-hk-vetmap-vet-019` 星寵 | 官方公告於 **2026-10-23 19:00 結業**，本庫仍 approved。應新增／更新結業狀態並停止當成可前往診所；保留歷史評論，不能直接刪除資料。公告由本輪原生瀏覽器即時頁面讀到，舊服務頁文字不應蓋過公告 | [星寵官方首頁](https://zodiacvet.com/zh/) |
| P0 `hk-69dceac485c5cd6a0637` LEAO 萊奧 | 庫內電話 25925376 不符現時官方 **23933381**；地址應完整為上海街 375 號地下 5–7 號舖。官網目前列每日 24 小時 | [官方聯絡頁](https://lamcvet.com/contact) |
| P0 `hk-69dcead9f1da3469d949` 東區動物醫院 | 庫內筲箕灣道 **256 號**，官網現為 **260 號**；29153999、全年 24 小時。改址需同步重新核實座標，不可只改文字留下舊點 | [Creature Comforts 官方](https://www.creaturecomforts.com.hk/en-tw) |
| P1 `clinic-hk-vetmap-vet-095` Harvest | 一般電話 34263500 正確；補急症專線 **31028528**。急症入口葵豐街 38–42 號 Magnet Place Tower 2 **地下 2 號舖**，專科在 9 樓 | [官方聯絡頁](https://hvoc.com.hk/en/contact-us/) |

Harvest 的 `clinic-hk-vetmap-seed`「豐盈動物腫瘤中心」位於同幢**地下 1 號舖**、09–19，官方可區分為 HVOC 腫瘤中心。不能僅因共用電話／同幢便與 HVSEH 急症條目自動合併，亦不能讓腫瘤中心入口顯示成 24 小時急症入口。

## 5. 九個補錄候選（不等於已批准九個淨新增）

以下名稱／地址／電話均有診所官方支持；本庫未找到對應名稱／電話。新增前仍需實體去重、地址座標核實、來源留存與窄範圍 migration。未知時間留空。

| 候選 | 已核實資料 | 服務時間及限制 | 官方來源 |
|---|---|---|---|
| 新界（北）動物醫療中心 NTN | 上水新豐路 50–52 號地下；25077411 | 每日 09:00–翌日 00:00；大部分公眾假期，不能推成所有假期／24 小時 | [NTN](https://www.ntnamc.vet/) |
| 護寵 PVH | 將軍澳唐賢街 33 號 Capri Place B1 B03；29888621 | 每日 10:00–20:00。FAQ 指 24 小時服務將來推出，**不是現有 24 小時服務** | [PVH](https://pvh-group.vet/) |
| 可愛動物醫院 Lovely | 旺角塘尾道 198 號；34820313 | 全年 24 小時急症 | [Lovely](https://www.1314pets.com/) |
| 新界動物急症醫院及影像診斷中心 PEC | 元朗水車館街 28 號萬金中心地下 33–40 號舖；21267440／21267441 | 24 小時急症。本庫沒有 Wellness 同址／同電話匹配，但外部舊名稱關係仍宜核對 | [PEC](https://pecvet.com/) |
| 長沙灣動物醫療中心 PetsRUs | 青山道 124–126 號 Spark City 1 樓；23383483 | 星期一至日，**具體時間未知**，官網叫人查詢最新應診時間 | [PetsRUs](https://petsrushk.com/) |
| 藍澳動物醫院 Nam Ao | 大角咀大全街 50 號地下；28667083 | 每日 10:00–19:00；不是搜尋常混入的外國 Blue Oasis | [Nam Ao](https://namaoanimalhospital.com/) |
| 皇家寵物醫院 Royal Pet Hospital | 天后歌頓道 9–11 號；21111891 | **官方自相矛盾**：09–22、00–23:59、24h 等字句並存；不可設定已確認營業中／24 小時 | [Royal Pet](https://royalpethospital.com/zh/) |
| VetiVa | 尖沙咀梳士巴利道 18 號 K11 Atelier，1906–1907 及 2005–2006 室；25921000；急症指引電話 64990999 | ER 全年 24 小時；地址由診療地點頁確認，不是僅憑公司註冊地址推斷 | [位置](https://www.vetiva.org/location)、[急症](https://www.vetiva.org/emergency-medicine-and-urgent-care) |
| Pets Central 西貢 | 宜春街 66 號地下 8 號舖及 7 號舖 1 樓；27920833 | 官方列 24 小時獸醫服務。本庫同門牌「西貢仁愛」是 **2 號舖／23944228**，不可按門牌誤合併 | [分院](https://pets-central.com/en/AboutUs/Hospitals)、[急症聯絡](https://pets-central.com/en/ContactHeadquarter) |

## 6. 15 筆過期時間的逐項處理

「可重核」表示本輪官方資料可支持重新建立證據；**還沒有改 expiry 或 production**。24 小時急症不表示普通門診／專科全天提供。

| 診所／ID | 本輪結果 | 官方來源 |
|---|---|---|
| Harvest `clinic-hk-vetmap-vet-095` | 可重核 24 小時急症；使用急症入口／電話，與 HVOC 分開 | [聯絡](https://hvoc.com.hk/en/contact-us/) |
| VEC `clinic-hk-vetmap-vet-158` | 可重核每日 24 小時；卑路乍街 136–142 號 B2–C；23342334，急症 68286620 | [關於](https://www.vec.com.hk/zh-hant/about) |
| VSH 九龍 `clinic-hk-vetmap-vet-060` | 可重核 24 小時急症；自由道 7 號地下至 1 樓、24082588；2025-07-01 起全部醫療服務集中九龍，勿新增灣仔舊址 | [官方](https://www.vsh.com.hk/en-tw)、[急症](https://www.vsh.com.hk/en-tw/emergency) |
| AMAH `clinic-hk-vetmap-vet-166` | 可重核 24 小時急症；普通門診 09–19；38998999 | [急症](https://amahvet.com.hk/primary_care/24-hour-emergency-service/) |
| SPCA 灣仔 `clinic-hk-vetmap-vet-031` | **有條件服務**：24 小時熱線 27111000 先分流／安排非辦公時間應診；不可標成隨時直接步入。普通門診週一至六 08:50–17:30 預約，週日／公眾假期急症；28020501 是一般電話 | [中心，頁面更新 2026-09-09](https://www.spca.org.hk/zh-hant/contact/spca-centres/hong-kong-centre-hq/)、[急症安排](https://www.spca.org.hk/zh-hant/contact/animal-welfare-emergencies/) |
| 城大 `hk-peace-avenue-veterinary-clinic---cityu-a` | 可重核 ER 24/7；急症 36503200、入口醫局街 202 號；一般 36503000 09–19，主址荔枝角道 339 號 | [服務](https://cityuvmc.com.hk/en/services/) |
| N24 `clinic-hk-vetmap-vet-124` | 可重核 24 小時診症／住院；電話 29565999、WhatsApp 91417514，不要把 WhatsApp 替換成主電話 | [官方](https://n24.vet/) |
| 維多利 `clinic-hk-vetmap-vet-117` | **暫不續認 24 小時**：同頁標題 24h，頁尾每日 07–21；舊 location 頁為預約制。24778929，需直接確認 | [官方首頁](https://victoriavetshk.com/chi-home)、[舊地點頁](https://victoriavetshk.com/chi-location) |
| AMC `hk-animal-medical-centre` | 可重核 24 小時；自由道 11 號 VAU Residence 地下 1 號舖、27134155，庫內地址本來已正確 | [聯絡](https://amcvet.com.hk/contact-us/) |
| 東區 `hk-69dcead9f1da3469d949` | 可重核 24 小時，但先修正門牌至 260 | [官方](https://www.creaturecomforts.com.hk/en-tw) |
| Creature Comforts 將軍澳 `clinic-hk-vetmap-vet-137` | 每日及公眾假期 08–20；唐俊街 21 號翩匯坊 G18、29157007；不是 24 小時分院 | [官方](https://www.creaturecomforts.com.hk/zh-tw) |
| Pets Central 旺角 `clinic-hk-vetmap-seed-pets-central` | 可重核 24 小時；上海街 484–488 號順明大廈 1–2 樓、23092139，現有資料匹配 | [分院](https://pets-central.com/en/AboutUs/Hospitals)、[急症聯絡](https://pets-central.com/en/ContactHeadquarter) |
| Pets Central 將軍澳 `clinic-hk-vetmap-vet-141` | 分院頁每日 08:30–20:30、22446684；**地址有官方矛盾**，詳見下一節，先不整筆重認 | [分院](https://pets-central.com/en/AboutUs/Hospitals) |
| Southside `clinic-hk-vetmap-vet-159` | 週一至五 10–19、六 10–18、日 10–14；The Pulse 2 樓 206–207、25153711 | [聯絡](https://www.southsidevets.hk/contactus) |
| Trinity `clinic-hk-vetmap-vet-156` | 週一至六 09–13／14–19，日 10–13／14–19；清風街 23 號、21165061。午休不可省略；不提供過夜／24 小時住院 | [聯絡](https://trinityvets.com.hk/contact/) |

## 7. 待釐清，不可猜測或直接套用

1. **南十字／九龍貓醫院**：`clinic-hk-vetmap-vet-005` 的鴨寮街 22 號／23092011 與[合作專科獸醫官方所列 Southern Cross](https://www.hkvetspecialist.com/zh-hk) 一致。需確認改名／承接關係再保留 ID 或建關聯。招聘中的 09:30–19:30 是員工工作時間，不是已核實門診時間；24 小時住院不是 24 小時接診。
2. **Pets Central 將軍澳**：官方分院頁為唐賢街 29 號 Brim 28 Alto 地下 3A，但首頁頁尾仍為唐德街 9 號將軍澳中心 B01A（本庫亦為此舊址）。需一則有日期的搬遷通知或直接確認；不憑較新外觀推斷。
3. **仁心／希望**：`clinic-hk-vetmap-vet-097` 城河道 5–7 號、26880840。第三方[Pet-a-hood](https://petahood.com/zh-HK/shop/S0267/caring-animal-clinic) 同頁「24h」及「希望 10–21」互相矛盾；改名、時間均未獲現行官方證據。
4. **新墟**：`clinic-hk-vetmap-vet-172` 有社交鏡像線索稱 2025-11-12 搬到鄉事會路 18–20 號明偉大樓 4–5 號舖，但未讀到原始官方帖，不能覆蓋。
5. **皇家／維多利**：官方時間衝突，維持未知／待確認，見上表。
6. **SAA**：庫內宏業西街 21 號雨後 4–5 舖與 AFCD 現列吻合；不要因舊捐款頁地址而倒退覆蓋。仍需補精確座標及門診時間。
7. **珍寵觀塘**：`clinic-hk-vetmap-vet-163` 已有通明街 9 號／23456504，v3 也已有 24 小時資料。用[分院官方頁](https://www.peticare.com.hk/keah) 加強來源即可，不能重複新增。

## 8. 建議實作順序與驗收（本輪未執行）

1. 結業、錯電話、錯址：先處理星寵、LEAO、東區；地址更新同時核對座標，保留原 ID／評論關聯及可回復備份。
2. 急症可用性：重核以上 15 筆；分開普通門診、24 小時急症、24 小時住院、熱線、預約／先致電條件、急症電話及入口。沒有證據的仍為未知，不承諾營業中。
3. 補錄九個候選：去重、核座標後才匯入；南十字等改名案例先建立沿革，避免多算或遺失評論。
4. 逐區覆核餘下 146 筆無時間資料，新增每個欄位的官方 URL、查核日期、證據摘要及下次覆核日。來源官網未寫的時段不推算，Google／社交報料作待核線索。
5. 到期前提醒：例如到期前 14 日建立覆核工作，避免再次整批靜默失效。過期資料可以標示「待重新確認」作參考，但不能冒充「目前營業中」。
6. 生產變更另以明確 ID、old-value／update-time 前置條件、欄位白名單及單次原子更新處理；更新後獨立公開讀回。不能把本研究 JSON 當可直接執行的 migration。

研究附件：`2026-11-07-clinic-catalog-proposals.json`。座標尚未為新增／搬遷候選重新核實，附件刻意不提供推測座標。沒有執行 build 或真機測試；這是資料研究，不是 App 驗收。

## 9. 本輪交付檢查

- JSON 解析成功；4 項優先修正、9 個補錄候選、5 個獨立身份／衝突待查項目（皇家時間衝突另列於補錄候選）。
- 所有引用的現有 clinic ID 均存在於本方 catalog。
- 過期時間覆核清單與 v1＋v2 的 15 個 clinic ID 完全一致，沒有漏項或重複。
- 修正、補錄候選及時間覆核均附來源；研究 JSON 共列 36 個不同來源網址，格式均為 HTTPS。這是網址格式檢查，不等於每個網址永久可用。
- 新文件空白字元檢查沒有報錯；既有 dirty files 未改動，沒有 commit／push 或 production 寫入。
