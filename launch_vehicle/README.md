# 衛星發射載具系統設計 —— SysML v2 圖形介面(STKER + SysML v2)

運載火箭和衛星本體最大的不同,是**構型會在飛行中改變**:一節燒完就拋、整流罩離開大氣就拋、最後只剩酬載。
這個案例用一份 SysML v2 文字模型同時描述三件事,並讓互動頁直接從模型畫出對應的圖:

| 面向 | SysML v2 構造 | 互動頁上的圖 |
|---|---|---|
| 結構 | `part def` 的組成(`part 子 : 型別[n]`)、變異點 `variation part def` / `variant part` | 結構視圖(General View):組成樹,目前選定的變體實框、候選虛框 |
| 行為 | `state def FlightSequence`:`entry; then …`、`state`、`transition first … accept 事件 if 條件 then …` | 狀態機視圖:轉移標上模擬算出的事件時刻,播放時標示目前狀態 |
| 時間切片 | `individual part flight001 : TLV2Flight { timeslice … then timeslice … }`,每段 `ref part :>> …` 列出還掛著的零件 | 時間切片視圖:每段的火箭剖面、起訖事件與質量 |

三者共用同一組事件名稱(Liftoff、MECO、StageSep、FairingJettison、SECO1、Apogee、SECO2、Deploy…),
模擬產生的事件順序必須與狀態機一致、時間切片必須首尾相接 —— 這些寫成 `lv_build.py` 的模型檢查。

參考:Ansys Innovation Space〈Introduction to SysML v2 — SysML v2 Examples, Lesson 3〉
(https://innovationspace.ansys.com/courses/courses/introduction-to-sysml-v2/lessons/sysml-v2-examples-lesson-3/)。

```
sysml/launch_vehicle.sysml ─┐ 結構、變異點、狀態機、時間切片、37 個參數(含出處)、6 個權衡變數、8 條需求、satisfy 追溯
                            │
lv_model.py ────────────────┼─ lv_build.py ──► launch_vehicle.html(互動頁)+ lv_report.json
  上升 / 入軌模擬、導引最佳化  │   模型檢查、跨案例比對、兩個變體、最大酬載表、SECO-1 高度掃描、JS 測試向量
                            │
lv_stker.py ── STKER ───────┘ geometry/stker_ascent.json
  C20 SimpleAscent、C13 vis-viva
../cubesat_trade/trade_report.json、../constellation_trade/constellation_report.json   跨案例單一來源
```

## 執行

```bat
python lv_stker.py          :: STKER:STK 等效 SimpleAscent 與 vis-viva(約 10 秒)
python lv_build.py          :: 產生互動頁(約 1 分鐘;--quick 沿用上次的最大酬載表與 SECO 掃描)
start launch_vehicle.html
```

`lv_build.py --strict`:模型檢查或跨案例比對未通過、或 STKER 結果過期(模型雜湊不同)時回傳 1。

## 載具與任務

- **TLV-2**:教學用的虛構兩節火箭,量級參考公開的小型運載火箭(起飛質量約 12.7 公噸),數值全部標 [假設]。
- **任務**:從旭海發射場把案例 3 的火山監測星座(700 km 最少 8 顆,單顆 9.565 kg 取自案例 2)一次送進 700 km 太陽同步軌道。
- **飛航**:垂直上升 → 踢角 → 一節重力轉彎 → 分離 → 二節線性正切律燃燒(途中拋整流罩)→ SECO-1 進轉移軌道
  → 滑行到遠地點 → 再點火圓化(SECO-2)→ 部署。
- **變異點**:二節真空發動機 A(25.8 kN、Isp 343 s、35 kg)vs B(40 kN、Isp 325 s、45 kg)。

## 結果(lv_build.py)

基準(變體 A、SECO-1 最低高度 180 km):8 條需求通過 7 條,**R-TTC-02(SECO-1 須在發射場遙測站可見)未通過**,仰角 2.3° < 5°。

| | A(基準) | B |
|---|---|---|
| 二節推進劑餘裕 | 94.0 kg | 45.0 kg |
| 最大軸向加速度 | 6.72 g ✔ | 8.56 g ✘(限制 7 g) |
| 拋罩時自由分子加熱 | 1,055 W/m² ✔ | 1,536 W/m² ✘(限制 1,135) |
| SECO-1 遙測仰角 | 2.30° ✘ | 8.62° ✔ |
| 700 km 最大酬載 | 202.7 kg | 149.6 kg |

- **B 推力大、重力損失小**,但比衝低、發動機重的代價更大;燒得快也讓整流罩在同樣高度拋棄時速度更高(加熱超標)、末段加速度超標。
- **A 的問題只在遙測**:SECO-1 太低、太遠。把權衡變數 K06(SECO-1 最低高度)從 180 km 拉到 **240 km**,仰角 5.33°,
  **8 條全部通過**,代價是推進劑餘裕 94.0 → 85.2 kg。不換發動機、不加下游站,只改導引約束。
- **部署在地球另一側**:轉移滑行約半圈(A 約 39 分鐘),部署時遙測仰角 −82°;要看到部署需要下游站或中繼(本案例未列為需求)。

## STKER 的角色

- **C20 運載器上升段(LaunchVehicle SimpleAscent)**:STK 的 Simple Ascent 只要「發射點 → 燃盡點 + 燃盡速度」。
  把物理模擬的 SECO-1 交給它,得到 STK 場景裡會看到的同一條軌跡。結果:兩端一致(終點差 81 m),
  但中段最多偏 57.9 km;一二節分離時的遙測仰角被高估 6.5°(B 為 13.5°)。
  **只用 STK SimpleAscent 檢查遙測可見性會偏樂觀** —— 它是幾何代理,沒有推力、質量與分節,事件時刻的位置要靠物理模擬給。
- **C13 脈衝機動(vis-viva)**:STKER `maneuver.vis_viva` 重算的圓化 Δv 與 lv_model 相差 1e-12 m/s 量級。

## 驗證

- OMG 官方 SysML v2 Pilot 0.63.1 解析與驗證:錯誤 0、警告 0(見上一節)。
- 模型檢查 10 項(含 Pilot 驗證未過期)、跨案例比對 3 項全部通過(單顆質量 = 案例 2、目標高度 = 案例 3 基準、衛星數 = 案例 3 在 700 km 的最少星座)。
- 互動頁的 JS 模擬對 Python 參考實作:24 組隨機設計(固定導引)最大相對差 2.2e-13;
  導引求解(Nelder–Mead + 方位修正)在 JS 重跑兩個變體,推進劑餘裕差 < 1e-11 kg。
- 導引最佳化:Nelder–Mead 迭代 70 次與 150 次結果相同;入軌高度誤差約 10 m、傾角誤差約 0.001°。

## 官方 SysML v2 Pilot 驗證與官方圖

模型通過 OMG 官方 SysML v2 Pilot Implementation(Jupyter 核心 0.63.1,含官方標準函式庫)的解析與驗證:**錯誤 0、警告 0**。
互動頁「官方記法對照」一節收錄 Pilot 以 `%viz` 產生的 5 張官方圖(General View 的組成、變異點、個體與時間切片、需求;
State Transition View 的飛航狀態機),與本頁由 `sysml_lite.py` 畫出的圖對照。

```bat
:: 需要 Pilot 的 conda 環境(Miniforge + jupyter-sysml-kernel,內含 OpenJDK 與 Graphviz)
%USERPROFILE%\miniforge3\envs\sysml\python.exe pilot\pilot_check.py --viz   :: → pilot/pilot_report.json、pilot/*.svg
python lv_build.py --quick                                                  :: 把官方圖與驗證結果放進互動頁
```

`pilot_report.json` 記錄模型雜湊;模型改過而沒有重跑 Pilot 時,互動頁與模型檢查會標示「過期」(`--strict` 回傳 1)。
不使用 `%publish`(核心設定指向外部伺服器),模型不送出本機。

第一次交給 Pilot 時有 55 個錯誤、20 個警告,全部集中在本專案子集解析器放行、但不合規格的寫法,結構部分(組成、變異點、個體、時間切片、redefines、satisfy)一次通過。修正如下:

| 問題 | 官方訊息 | 修正 |
|---|---|---|
| `accept Liftoff` 等 9 個事件名沒有型別 | Couldn't resolve reference to Type、A usage must be typed by definitions | 宣告 `item def Liftoff;` 等 9 個事件型別 |
| 轉移條件引用未定義的 `t`、`coast`、`apogee`、`altitude` | Couldn't resolve reference to Element | 在 `state def FlightSequence` 宣告 5 個狀態量(`elapsedTime`、`stateTime`、`altitude`、`apogeeAltitude`、`stage1Propellant`) |
| 需求約束引用的 `fom.*` 不在模型裡 | Couldn't resolve reference to Element 'fom' | 新增 `part def FiguresOfMerit`(8 個帶型別的屬性)與 `part fom`,值由 lv_model 算出 |
| `abs(...)` 無法解析 | Must invoke a behavior or a behavioral feature | 改用模擬算出的偏差量 `fom.inclinationDeviation`、`fom.insertionDeviation` |
| `[kN]`、`[kPa]` 不在官方 SI 函式庫 | Couldn't resolve reference to Element 'kN' | 改寫為 `[N]`、`[Pa]`;最大動壓、加速度改用 `PressureValue`、`AccelerationValue` |

修正後需求判定與全部數字不變。另在 `lv_build.py` 加兩項模型檢查,避免子集解析器再放行同類問題:
需求引用的 `fom.*` 都必須在 `FiguresOfMerit` 宣告;轉移條件引用的名稱必須是狀態量或模型裡存在的參數(兩項都以故意塞錯的名稱測過會擋下)。

## 解析器擴充

`tools/sysml_lite.py` 加入本案例用到的子集:`part def` 內的組成(含多重性)、`variation part def` / `variant part`、
`state def`(`entry; then`、`state`、`transition first … accept … [if …] then …`)、`individual part def` / `individual part`
與 `timeslice` / `then timeslice`(`ref part :>>`、`attribute`)。只讀進結構並做參照檢查,不做 SysML 語意推論;
巢狀狀態、action、port、connection 仍直接報錯。另加單位 N、kN、Pa、kPa、W/m²。其餘三個案例的模型解析結果不變。

## 假設與限制

- **[假設]**:載具全部參數、Cd 定值 0.4、結構動壓限制 55 kPa、酬載軸向加速度限制 7 g、整流罩拋棄加熱上限 1,135 W/m²、
  遙測最低仰角 5°、分離器每顆 3 kg、保留推進劑 20 kg;互動頁參數表以紅字標出。
- 物理模型:球形地球、點質量重力(不含 J2)、分段指數大氣、推力沿導引律無攻角限制;圓化為脈衝(不含有限燃燒損失)。
- 導引只有三個參數(踢角、線性正切律兩端),不是最佳控制;發射方位以割線法命中太陽同步傾角。
- 沒有落區、飛越安全(往南飛越呂宋)、二節離軌與碰撞迴避分析。
- 「SysML 圖形介面」是由本專案的文字模型子集自動繪製的檢視,不是 SysML v2 標準圖形記法(Graphical Notation)的完整實作;
  官方記法請看互動頁的 Pilot 官方圖(Pilot 本身也是以 PlantUML 近似繪製)。
