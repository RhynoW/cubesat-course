// FIREYE 6U 火山觀測立方衛星 —— 整體功能權衡模型(SysML v2 文字表示法子集,解析器 tools/sysml_lite.py)
//
// 單一來源:參數值、權衡變數的範圍、需求都只寫在這裡。
//   python trade_build.py   → 以本模型 + STKER 幾何(geometry/stker_geometry.json)產生 fireye_trade.html
//
// 參數出處(課程程式,file:line):
//   W3 = week03_budgets/week3_mission_budgets.py   W4 = week04_orbit/FIREYE_Volcano_FullScenario_Connect.txt
//   W6 = week06_thermal/week6_thermal_network.py   W7 = week07_power/week7_power_geometry.py
//   W12 = week12_payload_data/week12_data_budget.py
// 課程沒有定義、本模型自行假設的值標 [假設],請依實際元件替換。
// 本檔通過 OMG 官方 SysML v2 Pilot Implementation 的解析與驗證(python ../tools/pilot_check.py cubesat_trade --viz;結果見 pilot/pilot_report.json)。

package FireyeTrade {
    private import ScalarValues::*;
    private import ISQ::*;
    private import SI::*;
    private import MeasurementReferences::*;
    private import SIPrefixes::*;

    // ================================================================ 單位(標準函式庫沒有的;sysml_lite 比對換算係數)
    attribute <GHz> gigahertz : FrequencyUnit { :>> unitConversion : ConversionByPrefix { :>> prefix = giga; :>> referenceUnit = Hz; } }
    attribute <Wh> 'watt hour' : EnergyUnit { :>> unitConversion : ConversionByConvention { :>> referenceUnit = J; :>> conversionFactor = 3600; } }
    attribute <bps> 'bit per second' : BinaryDigitRateUnit = bit / s;
    attribute <Mbps> 'megabit per second' : BinaryDigitRateUnit { :>> unitConversion : ConversionByPrefix { :>> prefix = mega; :>> referenceUnit = bps; } }
    attribute <GB> gigabyte : StorageCapacityUnit { :>> unitConversion : ConversionByPrefix { :>> prefix = giga; :>> referenceUnit = B; } }
    attribute <dBi> 'decibel isotropic' : DimensionOneUnit = one;
    attribute <degC> 'degree celsius' : TemperatureDifferenceUnit = '°C';

    // ================================================================ 型別
    part def Orbit {
        doc /* 太陽同步圓軌道(OrbitWizard SunSynchronous);高度與成像錐由 STKER 逐格點運算 */
        attribute altitude : LengthValue;
        attribute imagerCone : Real;                // 成像錐半角 deg
    }

    part def ElectricalPower {
        doc /* 天頂體裝太陽板 + 電池 */
        attribute panelArea : AreaValue;
        attribute cellEfficiency : Real;
        attribute degradationPerYear : Real;
        attribute missionYears : Real;
        attribute batteryCapacity : EnergyValue;
        attribute dischargeEfficiency : Real;
        attribute batterySpecificEnergy : SpecificEnergyValue;
        attribute panelArealDensity : SurfaceDensityValue;
        attribute coreMass : MassValue;             // PCDU、配線板等不隨權衡變的部分
    }

    part def PowerLoads {
        doc /* 各模式的直流功耗(W3:53-58);發射機直流功耗 = 射頻功率 / 功放效率 */
        attribute bus : PowerValue;
        attribute adcs : PowerValue;
        attribute imager : PowerValue;
        attribute paEfficiency : Real;
    }

    part def Communication {
        doc /* S 波段下行(W3:73-90、W4:76-84) */
        attribute frequency : FrequencyValue;
        attribute txRfPower : PowerValue;
        attribute txLineLoss : Real;                // dB
        attribute txAntennaGain : Real;             // dBi
        attribute dataRate : BinaryDigitRateValue;
        attribute atmosphericLoss : Real;           // dB
        attribute polarizationLoss : Real;          // dB
        attribute groundGOverT : Real;              // dB/K
        attribute requiredEbN0 : Real;              // dB(未編碼 BPSK、BER 1e-5)
        attribute requiredMargin : Real;            // dB
        attribute frameEfficiency : Real;
    }

    part def Payload {
        doc /* 成像酬載與記錄器(W3:94、W12:45-48) */
        attribute imagingRate : BinaryDigitRateValue;
        attribute recorderCapacity : StorageCapacityValue;
        attribute recorderInitialFill : Real;
    }

    part def MassBudget {
        doc /* 質量預算(W3:39-49;6U 上限 12 kg)。EPS 由電池與太陽板推算 */
        attribute structure : MassValue;
        attribute adcs : MassValue;
        attribute obc : MassValue;
        attribute comm : MassValue;
        attribute payload : MassValue;
        attribute harness : MassValue;
        attribute marginStructure : Real;
        attribute marginEps : Real;
        attribute marginAdcs : Real;
        attribute marginObc : Real;
        attribute marginComm : Real;
        attribute marginPayload : Real;
        attribute marginHarness : Real;
        attribute massLimit : MassValue;
    }

    part def Thermal {
        doc /* 單節點軌道平均平衡溫度(簡化;課程 W6 是 1U 多節點暫態,600 km,與本 6U 案例不同) */
        attribute absorptivity : Real;
        attribute emissivity : Real;
        attribute surfaceArea : AreaValue;
        attribute sunProjectedArea : AreaValue;
        attribute earthViewFactor : Real;
        attribute albedo : Real;
        attribute earthIR : Real;                   // W/m^2
    }

    part def FiguresOfMerit {
        doc /* 預算模型的結果(trade_model.compute,幾何由 STKER 給;模型只宣告型別,不給值)。需求約束以 fom.* 引用 */
        attribute powerMargin : PowerValue;             // 軌道平均發電 − 負載(壽命末期)
        attribute batteryDoD : Real;                    // 最長日蝕的放電深度(比例)
        attribute massTotal : MassValue;                // 含餘裕總質量
        attribute linkMarginWorst : Real;               // 最遠通聯斜距的鏈路餘裕 dB
        attribute dataDownlinkPerDay : StorageCapacityValue;
        attribute dataGeneratedPerDay : StorageCapacityValue;
        attribute recorderPeak : StorageCapacityValue;  // 7 日模擬的記錄器峰值
        attribute revisitMaxGap : DurationValue;        // 火山群最長成像空窗
        attribute tempOrbitAvg : Real;                  // 軌道平均平衡溫度 °C
    }

    part def TradeVariable {
        doc /* 權衡變數:互動頁的滑桿。kind = "stker" 表示只能取 STKER 預算過的格點 */
        attribute target : String;
        attribute kind : String;
        attribute minimum : Real;
        attribute maximum : Real;
        attribute step : Real;
        attribute subsystem : String;
    }

    // ================================================================ 參數值(基準 = 課程 FIREYE)
    part orbit : Orbit {
        attribute redefines altitude = 700 [km];                  // W3:33、W4:48
        attribute redefines imagerCone = 40;                      // W4:68
    }

    part eps : ElectricalPower {
        attribute redefines panelArea = 0.12 [m^2];               // W7:39
        attribute redefines cellEfficiency = 0.28;                // W7:40
        attribute redefines degradationPerYear = 0.025;           // week07_primer:43(2~3 %/年)
        attribute redefines missionYears = 1;
        attribute redefines batteryCapacity = 40 [Wh];            // [假設]
        attribute redefines dischargeEfficiency = 0.9;            // week07_primer:87
        attribute redefines batterySpecificEnergy = 100 [Wh/kg];  // [假設] 鋰離子電池組
        attribute redefines panelArealDensity = 3 [kg/m^2];       // [假設] 含基板
        attribute redefines coreMass = 1.24 [kg];                 // [假設] 使基準 EPS = 2.0 kg(W3:41)
    }

    part loads : PowerLoads {
        attribute redefines bus = 3.0 [W];                        // W3:54
        attribute redefines adcs = 3.5 [W];                       // W3:55
        attribute redefines imager = 10.0 [W];                    // W3:56
        attribute redefines paEfficiency = 0.2857;                // W3:57:4 W 射頻 ↔ 14 W 直流
    }

    part comm : Communication {
        attribute redefines frequency = 2.25 [GHz];               // W3:73、W4:77
        attribute redefines txRfPower = 4 [W];                    // W4:80
        attribute redefines txLineLoss = 1.0 [dB];                // W3:79
        attribute redefines txAntennaGain = 0 [dBi];              // W4:82(isotropic)
        attribute redefines dataRate = 10 [Mbps];                 // W4:78
        attribute redefines atmosphericLoss = 0.5 [dB];           // W3:84
        attribute redefines polarizationLoss = 1.0 [dB];          // W3:85
        attribute redefines groundGOverT = 15 [dB/K];             // W3:86 [ASSUME]
        attribute redefines requiredEbN0 = 9.6 [dB];              // W3:89
        attribute redefines requiredMargin = 3 [dB];              // W3:90
        attribute redefines frameEfficiency = 0.9;                // W3:95
    }

    part payload : Payload {
        attribute redefines imagingRate = 5 [Mbps];               // W3:94、W12:45
        attribute redefines recorderCapacity = 5 [GB];            // W12:47
        attribute redefines recorderInitialFill = 0.25;           // W12:48
    }

    part mass : MassBudget {
        attribute redefines structure = 1.60 [kg];                // W3:40
        attribute redefines adcs = 1.20 [kg];
        attribute redefines obc = 0.20 [kg];
        attribute redefines comm = 0.50 [kg];
        attribute redefines payload = 2.50 [kg];
        attribute redefines harness = 0.60 [kg];
        attribute redefines marginStructure = 0.05;
        attribute redefines marginEps = 0.10;
        attribute redefines marginAdcs = 0.10;
        attribute redefines marginObc = 0.10;
        attribute redefines marginComm = 0.10;
        attribute redefines marginPayload = 0.15;
        attribute redefines marginHarness = 0.20;
        attribute redefines massLimit = 12 [kg];                  // W3:49
    }

    part thermal : Thermal {
        attribute redefines absorptivity = 0.65;                  // W6:51
        attribute redefines emissivity = 0.85;                    // W6:52
        attribute redefines surfaceArea = 0.267 [m^2];            // [假設] 6U 外形 10 × 22.6 × 34 cm
        attribute redefines sunProjectedArea = 0.06 [m^2];        // [假設] 平均投影面積
        attribute redefines earthViewFactor = 0.3;                // W6:41
        attribute redefines albedo = 0.30;                        // W6:39
        attribute redefines earthIR = 237;                        // W6:40
    }

    part fom : FiguresOfMerit;                                    // 值由 trade_model.py 算出,不寫在模型裡

    // ---------------------------------------------------------------- 權衡變數(互動頁滑桿)
    part <K01> kAltitude : TradeVariable {
        attribute redefines target = "orbit.altitude";
        attribute redefines kind = "stker";
        attribute redefines subsystem = "軌道";
    }
    part <K02> kCone : TradeVariable {
        attribute redefines target = "orbit.imagerCone";
        attribute redefines kind = "stker";
        attribute redefines subsystem = "酬載";
    }
    part <K03> kPanel : TradeVariable {
        attribute redefines target = "eps.panelArea";
        attribute redefines kind = "range";
        attribute redefines minimum = 0.06 [m^2];
        attribute redefines maximum = 0.25 [m^2];
        attribute redefines step = 0.01 [m^2];
        attribute redefines subsystem = "電源";
    }
    part <K04> kEff : TradeVariable {
        attribute redefines target = "eps.cellEfficiency";
        attribute redefines kind = "range";
        attribute redefines minimum = 0.26;
        attribute redefines maximum = 0.32;
        attribute redefines step = 0.005;
        attribute redefines subsystem = "電源";
    }
    part <K05> kBattery : TradeVariable {
        attribute redefines target = "eps.batteryCapacity";
        attribute redefines kind = "range";
        attribute redefines minimum = 10 [Wh];
        attribute redefines maximum = 120 [Wh];
        attribute redefines step = 5 [Wh];
        attribute redefines subsystem = "電源";
    }
    part <K06> kTxPower : TradeVariable {
        attribute redefines target = "comm.txRfPower";
        attribute redefines kind = "range";
        attribute redefines minimum = 1 [W];
        attribute redefines maximum = 10 [W];
        attribute redefines step = 0.5 [W];
        attribute redefines subsystem = "通訊";
    }
    part <K07> kTxGain : TradeVariable {
        attribute redefines target = "comm.txAntennaGain";
        attribute redefines kind = "range";
        attribute redefines minimum = 0 [dBi];
        attribute redefines maximum = 8 [dBi];
        attribute redefines step = 0.5 [dBi];
        attribute redefines subsystem = "通訊";
    }
    part <K08> kRate : TradeVariable {
        attribute redefines target = "comm.dataRate";
        attribute redefines kind = "range";
        attribute redefines minimum = 1 [Mbps];
        attribute redefines maximum = 50 [Mbps];
        attribute redefines step = 1 [Mbps];
        attribute redefines subsystem = "通訊";
    }
    part <K09> kGT : TradeVariable {
        attribute redefines target = "comm.groundGOverT";
        attribute redefines kind = "range";
        attribute redefines minimum = 6 [dB/K];
        attribute redefines maximum = 20 [dB/K];
        attribute redefines step = 0.5 [dB/K];
        attribute redefines subsystem = "通訊";
    }
    part <K10> kImgRate : TradeVariable {
        attribute redefines target = "payload.imagingRate";
        attribute redefines kind = "range";
        attribute redefines minimum = 1 [Mbps];
        attribute redefines maximum = 60 [Mbps];
        attribute redefines step = 1 [Mbps];
        attribute redefines subsystem = "酬載";
    }
    part <K11> kRecorder : TradeVariable {
        attribute redefines target = "payload.recorderCapacity";
        attribute redefines kind = "range";
        attribute redefines minimum = 1 [GB];
        attribute redefines maximum = 32 [GB];
        attribute redefines step = 1 [GB];
        attribute redefines subsystem = "酬載";
    }

    part <K12> kAlpha : TradeVariable {
        attribute redefines target = "thermal.absorptivity";
        attribute redefines kind = "range";
        attribute redefines minimum = 0.3;
        attribute redefines maximum = 0.95;
        attribute redefines step = 0.05;
        attribute redefines subsystem = "熱控";
    }

    // ================================================================ 需求
    requirement <'R-PWR-01'> powerPositive {
        doc /* 軌道平均發電(壽命末期)≥ 軌道平均負載(W3:109) */
        require constraint { fom.powerMargin >= 0 [W] }
    }
    requirement <'R-PWR-02'> batteryDepth {
        doc /* 最長日蝕的電池放電深度 ≤ 20 %(week07_primer:90、week03_primer:58) */
        require constraint { fom.batteryDoD <= 0.20 }      // 20 %
    }
    requirement <'R-MASS-01'> massLimit {
        doc /* 含餘裕總質量 ≤ 6U 上限 12 kg(W3:49) */
        require constraint { fom.massTotal <= mass.massLimit }
    }
    requirement <'R-COM-01'> linkMargin {
        doc /* 最遠通聯斜距的鏈路餘裕 ≥ 3 dB(W3:90;斜距取 STKER 通聯期間的最大值) */
        require constraint { fom.linkMarginWorst >= comm.requiredMargin }
    }
    requirement <'R-DATA-01'> downlinkCapacity {
        doc /* 每日可下傳資料量 ≥ 每日產生資料量(W3:123-128) */
        require constraint { fom.dataDownlinkPerDay >= fom.dataGeneratedPerDay }
    }
    requirement <'R-DATA-02'> recorderNoOverflow {
        doc /* 7 日模擬期間記錄器不溢出(W12:114-134,通聯與成像時段由 STKER 給) */
        require constraint { fom.recorderPeak <= payload.recorderCapacity }
    }
    requirement <'R-REV-01'> revisit {
        doc /* 火山群最長成像空窗 ≤ 24 h(week16_primer:179) */
        require constraint { fom.revisitMaxGap <= 24 [h] }
    }
    requirement <'R-THM-01'> thermalRange {
        doc /* 軌道平均平衡溫度在 0~40 °C(W6:166 的電池節點範圍;本模型是單節點簡化) */
        require constraint { fom.tempOrbitAvg >= 0 [degC] and fom.tempOrbitAvg <= 40 [degC] }
    }

    // ================================================================ 追溯
    satisfy powerPositive by eps;
    satisfy batteryDepth by eps;
    satisfy massLimit by mass;
    satisfy linkMargin by comm;
    satisfy downlinkCapacity by comm;
    satisfy recorderNoOverflow by payload;
    satisfy revisit by orbit;
    satisfy thermalRange by thermal;
}
