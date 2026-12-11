# 火山監測星座設計 —— Walker 構型權衡(STKER + SysML v2)

Week 16 的問題:單一火山重訪要 < 24 h、早期預警要 3 h,要幾顆衛星、幾個軌道面、什麼相位、放多高?成本多少?
課程用解析模型估,再拿 STK 的兩個構型校準。這裡改由 STKER 對 141 個 Walker 構型逐一計算每座火山的實際涵蓋,
需求與成本由 SysML 模型定義,在互動頁上即時判定。

```
sysml/volcano_constellation.sysml ─┐ 參數(含出處)、7 個權衡變數、4 條需求、satisfy 追溯
                                   │
week16 Walker Connect 腳本 ────────┼─ constellation_stker.py ── STKER ──► geometry/coverage.json
  (改高度、T/P/F)                  │    141 構型 × 20 座火山:平均重訪(同 STK RevisitTime FOM)、最長空窗、過境次數
                                   │
constellation_model.py ────────────┼─ constellation_build.py ──► constellation_trade.html + constellation_report.json
  成本、W16 解析模型               │
../cubesat_trade/trade_report.json ┘  單顆質量的來源(跨案例比對)
```

## 執行

```bat
python constellation_stker.py      :: STKER 涵蓋,141 構型,6 個平行程序約 36 分鐘(--quick 只算 2 個構型)
python constellation_build.py      :: 產生互動頁;--strict 時基準有需求未通過或跨案例不一致回傳 1
start constellation_trade.html
```

## 互動頁

- 權衡變數:K01 高度(600/700/800 km)、K02 衛星總數 T、K03 軌道面 P、K04 相位 F(只能取 STKER 算過的組合,選 T 後 P、F 自動限定)、
  K05 單顆成本、K06 共乘發射單價、K07 預算。
- 成本 vs 最差火山重訪:全部 141 構型,點任一點套用。
- 衛星數 vs 最差火山重訪:每個 T 取最佳 P/F,疊上 W16 解析模型。
- 各火山的平均重訪與最長空窗、相位 F 的影響、各高度的最少衛星數、追溯矩陣、redefines 寫回、JS / Python 一致性。

## 結果

基準 = Week 16 的 Walker 12/3/1 @ 700 km:最差火山平均重訪 2.05 h、最長空窗 4.95 h,重訪需求全部通過;
計畫成本 22.3 MUSD 超出 [假設] 的 20 MUSD 預算(R-COST-01 未通過)。

滿足 R-REV-01、R-REV-02、R-COV-01 的最少衛星數:

| 高度 | 構型 T/P/F | 最差火山平均重訪 | 成本 |
|---|---|---|---|
| 600 km | 9/3/1 | 2.64 h | 16.7 MUSD |
| 700 km | 8/4/2 | 2.96 h | 14.9 MUSD |
| 800 km | 8/2/0 | 2.36 h | 14.9 MUSD |

- **單顆衛星**:700 km 最差火山平均重訪 15.98 h(過 24 h 需求),但最長空窗 36.9 h;600 km 有 7 座火山 2 天內完全沒被涵蓋,
  與 week16_primer:24 的「600 km 有格點 2 天沒有 access」一致。
- **解析模型**:完整涵蓋的 136 個構型中,STKER 的平均重訪是 W16 解析模型的 4.2–6.6 倍,與課程以 STK 校準的 k = 5.9 一致。
- **指標決定答案**:課程以平均重訪估「3 h 約需 6 顆」;以最差那座火山為準,700 km 最好的 6 顆構型(6/2/1)是 3.39 h,要 8 顆。
- **相位 F 不花錢但有影響**:700 km 6 顆、2 面時 F = 0 是 3.96 h、F = 1 是 3.39 h。

## 驗證

- STKER 的涵蓋計算(registry C09)已對 STK 驗證:同一份 Week 16 腳本的 1 顆與 Walker 3×4 F=1,90 格點中 88 點的平均重訪相對差 ≤ 1%。
  逐點比對需要 `C:\STK_Reports\week16_revisit_*.txt`,本機沒有,這次沒有重跑。Walker 產生(C10)與太陽同步種子(C11/C12)同樣已驗證。
- 單顆質量 9.565 kg 由 `constellation_build.py` 對案例 2 的 `trade_report.json` 比對(跨案例單一來源)。
- 互動頁的 JS 模型對 Python 參考實作 300 組測試向量逐值比對。

## 假設與限制

- **[假設]**:單顆成本 1.5 MUSD、共乘發射 6,000 USD/kg、營運 0.1 MUSD/顆/年、任務 3 年、預算 20 MUSD,互動頁參數表以紅字標出。
- 涵蓋點是 FIREYE 的 20 座火山(含夏威夷 Mauna Loa、阿留申群島),不是 Week 16 的 90 格點區域;需求看最差那座。
- 分析期間 2 日(同 Week 16 腳本),不分日夜(熱紅外夜間也能觀測,week16_primer:10);沒有光照、雲量、指向機動。
- 構型限於 T ≤ 24、P 與每面顆數 ≤ 9,相位只算 F ∈ {0, 1, P/2}。
