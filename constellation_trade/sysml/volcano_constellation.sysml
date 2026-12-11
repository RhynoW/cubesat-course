// 火山監測星座設計 —— Walker Delta 構型權衡(SysML v2 文字表示法子集,解析器 tools/sysml_lite.py)
//
// 單一來源:參數、權衡變數、需求都只寫在這裡。
//   python constellation_build.py → 以本模型 + STKER 涵蓋(geometry/coverage.json)產生 constellation_trade.html
//
// 出處:W16 = week16_constellation/week16_constellation_tradeoff.py、P16 = primers/week16_primer.md、
//       W3 = week03_budgets/week3_mission_budgets.py、CT = cubesat_trade(案例 2)
// 課程沒有定義、本模型自行假設的值標 [假設]。
// 本檔通過 OMG 官方 SysML v2 Pilot Implementation 的解析與驗證(python ../tools/pilot_check.py constellation_trade --viz;結果見 pilot/pilot_report.json)。

package VolcanoConstellation {
    private import ScalarValues::*;
    private import ISQ::*;
    private import SI::*;

    // ================================================================ 型別
    part def WalkerConstellation {
        doc /* Walker Delta T/P/F,太陽同步、40° 成像錐(W16:41-42);構型只能取 STKER 預算過的組合 */
        attribute altitude : LengthValue;
        attribute totalSatellites : Integer;
        attribute planes : Integer;
        attribute phasing : Integer;
        attribute imagerCone : Real;
    }

    part def SatelliteUnit {
        doc /* 單顆 FIREYE 6U(質量取自案例 2 的基準設計,constellation_build.py 會比對) */
        attribute mass : MassValue;
        attribute unitCost : Real;                  // 百萬美元(MUSD)/ 顆
    }

    part def Programme {
        doc /* 計畫成本:製造 + 共乘發射 + 營運 */
        attribute launchCostPerKg : Real;           // MUSD / kg
        attribute opsCostPerSatYear : Real;         // MUSD / 顆 / 年
        attribute missionYears : Real;
        attribute budget : Real;                    // MUSD
    }

    part def MissionNeed {
        doc /* 火山監測的重訪需求(P16:8-10) */
        attribute monitoringRevisit : DurationValue;
        attribute earlyWarningRevisit : DurationValue;
        attribute analyticLatitude : Real;          // W16 解析模型的代表緯度 deg
    }

    part def FiguresOfMerit {
        doc /* 星座的結果(constellation_model.compute,涵蓋由 STKER 給;模型只宣告型別,不給值)。需求約束以 fom.* 引用 */
        attribute worstAvgRevisit : DurationValue;      // 20 座火山中最差的平均重訪
        attribute uncoveredVolcanoes : Integer;         // 2 日內一次都沒被涵蓋的火山數
        attribute programmeCost : Real;                 // 計畫總成本 MUSD
    }

    part def TradeVariable {
        doc /* 權衡變數:kind = "stker" 只能取預算過的構型 */
        attribute target : String;
        attribute kind : String;
        attribute minimum : Real;
        attribute maximum : Real;
        attribute step : Real;
        attribute subsystem : String;
    }

    // ================================================================ 參數值(基準 = Week 16 的 Walker 3×4、F = 1)
    part constellation : WalkerConstellation {
        attribute redefines altitude = 700 [km];                  // W16:41
        attribute redefines totalSatellites = 12;                 // week16 Connect:Walker 3 × 4
        attribute redefines planes = 3;
        attribute redefines phasing = 1;
        attribute redefines imagerCone = 40;                      // W16:42
    }

    part satellite : SatelliteUnit {
        attribute redefines mass = 9.565 [kg];                    // CT 基準總質量(= W3 含餘裕)
        attribute redefines unitCost = 1.5;                       // [假設] 6U 平台 + 熱紅外酬載
    }

    part programme : Programme {
        attribute redefines launchCostPerKg = 0.006;              // [假設] 共乘約 6,000 USD/kg
        attribute redefines opsCostPerSatYear = 0.1;              // [假設]
        attribute redefines missionYears = 3;                     // [假設]
        attribute redefines budget = 20;                          // [假設] MUSD
    }

    part need : MissionNeed {
        attribute redefines monitoringRevisit = 24 [h];           // P16:9 單一火山 < 24 hr
        attribute redefines earlyWarningRevisit = 3 [h];          // P16:9、W16:45
        attribute redefines analyticLatitude = 42.5;              // W16:43
    }

    part fom : FiguresOfMerit;                                    // 值由 constellation_model.py 算出,不寫在模型裡

    // ---------------------------------------------------------------- 權衡變數
    part <K01> kAltitude : TradeVariable {
        attribute redefines target = "constellation.altitude";
        attribute redefines kind = "stker";
        attribute redefines subsystem = "構型";
    }
    part <K02> kTotal : TradeVariable {
        attribute redefines target = "constellation.totalSatellites";
        attribute redefines kind = "stker";
        attribute redefines subsystem = "構型";
    }
    part <K03> kPlanes : TradeVariable {
        attribute redefines target = "constellation.planes";
        attribute redefines kind = "stker";
        attribute redefines subsystem = "構型";
    }
    part <K04> kPhasing : TradeVariable {
        attribute redefines target = "constellation.phasing";
        attribute redefines kind = "stker";
        attribute redefines subsystem = "構型";
    }
    part <K05> kUnitCost : TradeVariable {
        attribute redefines target = "satellite.unitCost";
        attribute redefines kind = "range";
        attribute redefines minimum = 0.5;
        attribute redefines maximum = 4;
        attribute redefines step = 0.1;
        attribute redefines subsystem = "成本";
    }
    part <K06> kLaunch : TradeVariable {
        attribute redefines target = "programme.launchCostPerKg";
        attribute redefines kind = "range";
        attribute redefines minimum = 0.002;
        attribute redefines maximum = 0.03;
        attribute redefines step = 0.001;
        attribute redefines subsystem = "成本";
    }
    part <K07> kBudget : TradeVariable {
        attribute redefines target = "programme.budget";
        attribute redefines kind = "range";
        attribute redefines minimum = 5;
        attribute redefines maximum = 80;
        attribute redefines step = 1;
        attribute redefines subsystem = "成本";
    }

    // ================================================================ 需求
    requirement <'R-REV-01'> monitoring {
        doc /* 每座火山的平均重訪 ≤ 24 h(看最差的那座,P16:20-25) */
        require constraint { fom.worstAvgRevisit <= need.monitoringRevisit }
    }
    requirement <'R-REV-02'> earlyWarning {
        doc /* 火山早期預警:每座火山的平均重訪 ≤ 3 h(P16:9、W16:45) */
        require constraint { fom.worstAvgRevisit <= need.earlyWarningRevisit }
    }
    requirement <'R-COV-01'> allCovered {
        doc /* 2 日內每座火山都至少被涵蓋一次(P16:24:600 km 單顆有格點 2 天完全沒有 access) */
        require constraint { fom.uncoveredVolcanoes == 0 }
    }
    requirement <'R-COST-01'> withinBudget {
        doc /* 計畫總成本(製造 + 發射 + 營運)≤ 預算 */
        require constraint { fom.programmeCost <= programme.budget }
    }

    // ================================================================ 追溯
    satisfy monitoring by constellation;
    satisfy earlyWarning by constellation;
    satisfy allCovered by constellation;
    satisfy withinBudget by programme;
}
