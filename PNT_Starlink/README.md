# 獨立章節 9 — Starlink 機會訊號(SoOP)都卜勒定位

GNSS 被干擾時,只聽 Starlink 下行訊號的都卜勒,能把接收端定位到多準?
STK 負責星曆與座標框架(MEME 外部星曆 + 兩種 TLE 的 SGP4),Python 負責觀測量與估測。

**招牌發現:評估基準本身不夠準。** SpaceX 自己的 MEME 星曆在發布後第 7 小時,自報 1σ 已達 174 m ——
與要被評分的 TLE 同一個量級。整套評分照跑、沒有任何步驟報錯,結論卻沒有意義。
因此選星設三道門檻:真值星齡 ≤ 2 h、自報 σ ≤ 20 m、TLE epoch ≤ 視窗起點,並寫進驗證段。

| 文件 | 內容 |
|---|---|
| [PNTStarlink_Primer.md](PNTStarlink_Primer.md) | 基礎知識導論(觀念、三種星曆、兩種框架、真值門檻、結果) |
| [PNTStarlink_Lab_Handout.md](PNTStarlink_Lab_Handout.md) | 實驗單(Part A–E + 驗證段) |
| [PNT_Starlink.ipynb](PNT_Starlink.ipynb) | notebook 版(`pnt_make_notebook.py` 產生) |
| [chapter_pnt_starlink.html](chapter_pnt_starlink.html) | 展示頁(`pnt_make_html.py` 產生,數字從結果檔讀) |

## 執行

```bat
python pnt_fetch_data.py      :: 下載 TLE / MEME、選星、三道門檻 → data/selection.json
python pnt_build.py           :: STK 12:建場景、匯出地固座標 → stk_export/
python pnt_sim.py --stk-dir stk_export --pred-kind supgp --baseline-sweep --window-sweep --out results_stk_supgp
python pnt_sim.py --stk-dir stk_export --pred-kind gp    --baseline-sweep --window-sweep --out results_stk_gp
python pnt_sim.py --stk-dir stk_export --pred synthetic --sweep --out results_stk_syn
python pnt_sim.py --sweep --out results_synthetic           :: 合成 Walker 星座,不需 STK
python pnt_ephem_age.py       :: 星曆老化(需另一個專案的歷史存檔,路徑見 --raw-dir / --tle-dir)
python pnt_plot.py            :: 圖 → figures/
python pnt_verify.py > results_verify.txt   :: 驗證段(STK 12)
python pnt_make_html.py --verify-log results_verify.txt
python pnt_make_notebook.py
```

`stk_export/`、`results_*/`、`figures/` 都附在資料夾裡,沒有 STK 也能從 `pnt_sim.py` 開始。
MEME 原始檔(約 1.4 MB/顆)、`.e` 檔與全目錄 TLE 不進版控(`.gitignore`),由 `pnt_fetch_data.py` 重新下載。

注意:MEME 只公開最新一份,而 `pnt_fetch_data.py` 的預設時段(2026-11-11 21:00 UTC)要求 MEME 在該時段前 2 小時內起算。
換日之後重跑,要用 `--start` 指定新的時段(選在最新一批 MEME 起點之後 0.5–2 小時內),並同步修改 `PNT_Starlink_Connect.txt` 的 `SetAnalysisTimePeriod`
(`pnt_build.py` 會檢查兩者一致)。

## 不開 STK:用 STKER 取代場景運算

`pnt_stker.py` 讀和 `pnt_build.py` 相同的兩份 Connect 腳本,由 STKER(`../stker`)離線算出同格式的
`states.csv` / `access.csv` / `meta.json`,約 5 秒(STK 建場景 + 匯出要數分鐘,且要授權與 GUI)。

```bat
python pnt_stker.py --compare stk_export        :: → stker_export/,並與 STK 匯出逐筆比對(compare.json)
python pnt_sim.py --config config/params.json --stk-dir stker_export --pred synthetic --out results_mbse_stker
python mbse.py verify --results results_mbse_stker --strict
```

對 `stk_export/`(STK 產生,59 顆 × MEME / SUPGP / GP,10 s 間隔)的比對:

| 項目 | 結果 |
|---|---|
| 腳本驗證(L1/L2) | OK 363、WARN 1(`SetUnits` 為舊指令,STK 仍 ACK) |
| 狀態 32,037 筆 | 位置差 11.7 m(中位數)、12.4 m(最大);三種星曆完全相同 |
| 上列差異的成因 | 擬合成**一個常數旋轉**後殘差:單一時刻 < 0.02 cm、整段 30 分鐘一個旋轉 0.26 cm → 傳播(SGP4、MEME Lagrange、J2000→ICRF)與 STK 一致,差的只是 EOP(STKER 預設 UT1=UTC、無極移;STK 用了它自己的 EOP 檔) |
| Access 118 段 | 區間數 118 / 118 全部相同;起訖時間差中位數 0.005 s、最大 0.009 s |
| 端到端(`pnt_sim` 同 config、同種子) | 合成誤差 P0–P3 × A/B/C、實際 GP TLE × A/B/C:P90 相對差 ≤ 0.01%;8 條需求判定完全相同 |

- `--eop <EOP 檔>`:改用 EOP(STK / CelesTrak `EOP-v1.1` 格式)。要和某一台 STK 逐公分一致,給那台 STK 的 EOP 檔;
  CelesTrak 的實際值和 `stk_export` 差 23 m,表示產生 `stk_export` 的 STK 用的不是實際值(推測是較舊的預報檔)。
- 只有遇到 STKER 不支援的指令或物件才需要回到 `pnt_build.py`;`pnt_stker.py` 遇到 Connect ERROR 會直接停止。
- 陷阱:讀 `.e` 檔必須處理 `DistanceUnit`。若一律當公尺,`DistanceUnit Kilometers` 的 `.e`(MEME 轉出的就是)會小 1000 倍;STKER `physics/ephemfile.py` 已依 `DistanceUnit` 換算。

## 模型驅動：參數單一來源與需求追溯（SysML v2）

模擬參數、選星門檻與需求只在 `sysml/starlink_sop.sysml` 維護；`pnt_fetch_data.py --config` 與 `pnt_sim.py --config` 讀它產生的 `config/params.json`。

```bat
python mbse.py config                                          :: 模型 → config/params.json
python pnt_fetch_data.py --config config/params.json           :: 站址、遮罩、真值門檻(2 h、20 m)取自模型
python pnt_stker.py --compare stk_export                       :: STKER 場景運算 + 等效性比對(供 R-EQV-*)
python pnt_sim.py --config config/params.json --sweep --out results_mbse
python pnt_sim.py --config config/params.json --stk-dir stk_export --pred synthetic --out results_mbse_stk
python mbse.py report --results results_mbse                   :: verification.json + dashboard.html
python mbse.py verify --results results_mbse_stk --strict      :: CI：FAIL / 結果過期 / Connect 不一致 → 離開碼 1
```

- **單一來源**：數值只寫在 `.sysml`。`mbse.py` 的 `BINDINGS` 只描述「哪個參數給 `pnt_sim.py` 的哪個引數」。
- **結果版本**：`summary.json` 記錄 `config_hash`，`verify` 據此判斷 `CURRENT` / `STALE` / `UNTRACED`。用命令列覆寫 config 的執行不記雜湊。
- **參數副本**：站址與遮罩在 `PNT_Starlink_Connect.txt`、`data/selection.json`、`stk_export/meta.json`、`stker_export/meta.json` 各有一份（STK 腳本與資料檔需要）。`verify` 逐項比對，不一致就列出（`--strict` 回傳 1）；時段由 MEME 可用時間決定，不在模型內。
- **需求（14 條，四類）**：
  - 效能 `R-PERF-*`：情境 / 模式 / 指標 / 上限，對 `summary.json`。結果過期（STALE）時判定改為「結果過期」，不會沿用舊的 PASS。`--pred real` 只有「實際 TLE」一組情境，P0–P3 需求顯示「無資料」。
  - 設計約束 `R-DES-*`：直接對模型參數求值（例如 `distance(rover, base) <= 50 [km]`）。
  - 資料品質 `R-DATA-*`：本章的真值與預測門檻，對 `data/selection.json` 逐顆衛星檢查（MEME 星齡 ≤ 2 h、自報 σ ≤ 20 m、TLE epoch 早於視窗）。
  - STKER 等效 `R-EQV-*`：對 `stker_export/compare.json`（Access 起訖差 ≤ 0.05 s、區間數相同、旋轉擬合殘差 ≤ 1 cm）。
  - 資料檢查用 `DataBound`：`file` + `path`（`[]` 逐項、`*` 逐值）+ `agg`（max / min / count）+ `dataUnit`，新增一條檢查不必改程式。
- **儀表板**：`<results>/dashboard.html`，離線可開；參數副本一致性、需求表（含單位與資料來源）、追溯矩陣、誤差圖、沿軌 / 基線 / 視窗掃描、E–N 散佈、實測星曆誤差、STKER vs STK 等效性、參數表。
- `../tools/sysml_lite.py` 只解析本專案用到的 SysML v2 子集，不支援的語法會報錯並給行號。

## 檔案

| 檔案 | 用途 | 需要 STK |
|---|---|---|
| `pnt_fetch_data.py` | 下載 TLE / MEME、sgp4 預篩、真值與預測門檻 | 否(需網路) |
| `pnt_meme_to_e.py` | MEME(Modified ITC)→ STK `.e`,另輸出自報 σ | 否 |
| `PNT_Starlink_Connect.txt` | 靜態 Connect 腳本:情境、站址、遮罩 | 是 |
| `pnt_build.py` | 產生衛星段 Connect(`data/pnt_sats_Connect.txt`)、建場景、匯出地固狀態 | 是 |
| `pnt_stker.py` | 用 STKER 離線重算場景(取代 `pnt_build.py` 的 STK 匯出),`--compare` 與 STK 匯出比對 | 否 |
| `pnt_sim.py` | 觀測量、三種估測模式、蒙地卡羅、基線 / 視窗 / 誤差掃描 | 否 |
| `pnt_ephem_age.py` | 星曆誤差隨預測星齡成長(MEME 對 MEME、TLE 對 MEME) | 否 |
| `pnt_observability.py` | 估測模式的可觀測性:條件數、形式 σ、DOP、相關係數、收斂、天空圖 → `results_obs/` | 否 |
| `pnt_residuals.py` | 殘差時間序列、逐衛星統計、ACF、常態性 → `results_resid/` | 否 |
| `pnt_freq_sensitivity.py` | CFO 突變與衛星頻偏漂移敏感度 → `results_freq/` | 否 |
| `pnt_raim.py` | 離群剔除(規則預先寫死)與原始結果並列 → `results_raim/` | 否 |
| `pnt_plot.py` | 章節圖表 | 否 |
| `pnt_alt_sources.py` | 延伸閱讀的量級表:各 LEO 星座的最大都卜勒、每 m/s 對應的 Hz、過頂時間(搭配 `PNTStarlink_替代來源.md`) | 否 |
| `pnt_capture.py` | STK GUI 畫面擷取 → `figures/stk_*.png` | 是 |
| `video/pnt_video_capture.py` | 說明影片的 STK 3D 擷取序列 → `video/frames/` | 是 |
| `video/make_pnt_video.py` | 合成 1 分 52 秒說明影片(中文旁白)→ `video/pnt_starlink_112s.mp4` | 否 |
| `pnt_verify.py` | 驗證段 | 是 |
| `pnt_deck.py` | 簡報內容(`python ../tools/make_pptx.py PNT_Starlink`) | 否 |
| `sysml/starlink_sop.sysml` | 參數單一來源、需求與追溯（SysML v2 文字表示法） | 否 |
| `../tools/sysml_lite.py` | SysML v2 子集解析器、單位換算、約束求值(與 `cubesat_trade/` 共用) | 否 |
| `mbse.py` | `config` / `verify` / `report`：產生 config、自動檢查需求、比對 Connect 腳本、產生儀表板 | 否 |
| `dashboard_template.html` | 儀表板樣板 | 否 |

## 三個不會報錯的陷阱

1. **真值與預測不可對調。** MEME(Modified ITC 格式)是公尺級、TLE 是公里級;拿 TLE 當真值、MEME 當預測,量到的是評分者自己的誤差。
2. **合成誤差的沿軌漂移要從觀測視窗起點算,不能從情境 epoch 起算。** 起點在 6 小時內隨機抽時,從 epoch 起算會讓 P1 標稱沿軌 10 m、實際注入約 118 m,
   合成星座的定位誤差被灌大約 5–10 倍(P1 10 倍、P2 與 P3 約 5 倍),並得出「單站誤差約為沿軌星曆誤差的 4–8 倍」的錯誤結論。
   正確起算時,合成星座(`results_synthetic/`)的單站(B)約為沿軌誤差的 0.8–0.9 倍,差分(C)約為 4–5%(Primer 6.6 節)。
3. **視窗要放在 MEME 剛發布後。** 放在下載後約 7 小時,真值 σ 已與受評的 TLE 同量級(真值門檻,見 Primer 第 4 節)。
