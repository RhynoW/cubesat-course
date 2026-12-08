// Starlink SoOP 都卜勒定位 —— 系統模型（單一參數來源 + 需求）
//
// 這個檔案是參數與需求的唯一來源：
//   python mbse.py config   → config/params.json（供 pnt_fetch_data.py / pnt_sim.py --config 讀取）
//   python mbse.py verify   → 以 <results>/summary.json 自動檢查需求，並比對
//                             PNT_Starlink_Connect.txt 的站址與遮罩是否與本模型一致
//   python mbse.py report   → results/dashboard.html（參數、結果、需求追溯可視化）
//
// 語法為 SysML v2 文字表示法的子集（見 sysml_lite.py 開頭說明）。
// 本檔通過 OMG 官方 SysML v2 Pilot Implementation 的解析與驗證(python ../tools/pilot_check.py PNT_Starlink --viz;結果見 pilot/pilot_report.json)。

package StarlinkSoOP {
    private import ScalarValues::*;
    private import ISQ::*;
    private import SI::*;
    private import MeasurementReferences::*;
    private import SIPrefixes::*;

    // ================================================================ 單位(標準函式庫沒有的;sysml_lite 比對換算係數)
    attribute <GHz> gigahertz : FrequencyUnit { :>> unitConversion : ConversionByPrefix { :>> prefix = giga; :>> referenceUnit = Hz; } }

    calc def distance {
        doc /* 兩個地面站的直線距離(WGS84 大地座標 → ECEF);mbse.py 以 sysml_lite._distance 計算 */
        in a : Site;
        in b : Site;
        return : LengthValue;
    }

    // ================================================================ 型別
    part def Site {
        doc /* 地面站（WGS84 大地座標） */
        attribute latitude : Real;
        attribute longitude : Real;
        attribute height : LengthValue;
    }

    part def Receiver {
        doc /* 接收機量測特性 */
        attribute carrierFrequency : FrequencyValue = 11.45 [GHz];
        attribute rangeRateNoise : SpeedValue;      // 距離率雜訊 1σ
        attribute measurementRate : FrequencyValue;
    }

    part def Constellation {
        doc /* 訊號源星座的誤差特性 */
        attribute satClockBiasSigma : SpeedValue;   // 各衛星發射頻偏 1σ（以距離率表示）
    }

    part def EphemErrorProfile {
        doc /* 星曆誤差情境（RTN 1σ；均為待驗證的假設） */
        attribute label : String;
        attribute radial : LengthValue;
        attribute alongTrack : LengthValue;
        attribute crossTrack : LengthValue;
        attribute alongTrackDrift : SpeedValue;
    }

    part def Estimator {
        doc /* 批次加權最小二乘定位估測器 */
        attribute modes : String;                   // A 單站 / B 單站+估衛星頻偏 / C 差分
        attribute observationWindow : DurationValue;
        attribute elevationMask : Real;             // 度
        attribute maxSatellites : Integer;
        attribute minSatellites : Integer;
        attribute initialOffset : LengthValue;      // 初始位置水平偏移
        attribute heightAidSigma : LengthValue;     // 0 = 不用高度輔助
    }

    part def Campaign {
        doc /* 模擬設定（STK 時段由 MEME 可用時間決定，見 pnt_fetch_data.py，不在本模型） */
        attribute epoch : String;                   // 合成星座 / TLE 模式的起點，UTC ISO 8601
        attribute startSpan : DurationValue;        // 蒙地卡羅隨機起點範圍
        attribute monteCarloRuns : Integer;
        attribute seed : Integer;
    }

    part def TruthGate {
        doc /* 真值與預測的資格門檻（pnt_fetch_data.py 選星時套用；本章「評估基準本身不夠準」的對策） */
        attribute maxMemeAge : DurationValue;       // MEME 星曆起點到視窗結束的最長時間
        attribute maxMemeSigma : LengthValue;       // 視窗內 MEME 自報 3D 1σ 上限
    }

    part def EquivalenceCriteria {
        doc /* STKER 取代 STK 的等效準則（pnt_stker.py --compare 的結果必須滿足） */
        attribute maxAccessEdgeError : DurationValue;
        attribute maxRotationResidual : LengthValue;   // 位置差擬合成一個常數旋轉（EOP）後的殘差
    }

    // ================================================================ 參數值（單一來源）
    part rover : Site {
        doc /* 待定位接收端（桃園） */
        attribute redefines latitude = 24.993;
        attribute redefines longitude = 121.301;
        attribute redefines height = 100 [m];
    }

    part base : Site {
        doc /* 已知座標基準站（新竹） */
        attribute redefines latitude = 24.787;
        attribute redefines longitude = 120.997;
        attribute redefines height = 70 [m];
    }

    part receiver : Receiver {
        attribute redefines rangeRateNoise = 0.05 [m/s];
        attribute redefines measurementRate = 1 [Hz];
    }

    part starlink : Constellation {
        attribute redefines satClockBiasSigma = 0.5 [m/s];
    }

    part <P0> ephemP0 : EphemErrorProfile {
        attribute redefines label = "P0 無星曆誤差";
        attribute redefines radial = 0 [m];
        attribute redefines alongTrack = 0 [m];
        attribute redefines crossTrack = 0 [m];
        attribute redefines alongTrackDrift = 0 [m/s];
    }

    part <P1> ephemP1 : EphemErrorProfile {
        attribute redefines label = "P1 精密軌道（~10 m）";
        attribute redefines radial = 2 [m];
        attribute redefines alongTrack = 10 [m];
        attribute redefines crossTrack = 3 [m];
        attribute redefines alongTrackDrift = 0.01 [m/s];
    }

    part <P2> ephemP2 : EphemErrorProfile {
        attribute redefines label = "P2 預測星曆（~100 m）";
        attribute redefines radial = 10 [m];
        attribute redefines alongTrack = 100 [m];
        attribute redefines crossTrack = 20 [m];
        attribute redefines alongTrackDrift = 0.05 [m/s];
    }

    part <P3> ephemP3 : EphemErrorProfile {
        attribute redefines label = "P3 TLE 等級（~1 km）";
        attribute redefines radial = 100 [m];
        attribute redefines alongTrack = 1 [km];
        attribute redefines crossTrack = 200 [m];
        attribute redefines alongTrackDrift = 0.5 [m/s];
    }

    part estimator : Estimator {
        attribute redefines modes = "ABC";
        attribute redefines observationWindow = 120 [s];
        attribute redefines elevationMask = 25;
        attribute redefines maxSatellites = 6;
        attribute redefines minSatellites = 3;
        attribute redefines initialOffset = 10 [km];
        attribute redefines heightAidSigma = 0 [m];
    }

    part truthGate : TruthGate {
        attribute redefines maxMemeAge = 2 [h];
        attribute redefines maxMemeSigma = 20 [m];
    }

    part stkerEquivalence : EquivalenceCriteria {
        attribute redefines maxAccessEdgeError = 0.05 [s];
        attribute redefines maxRotationResidual = 1 [cm];
    }

    part campaign : Campaign {
        attribute redefines epoch = "2026-11-12T04:00:00";
        attribute redefines startSpan = 6 [h];
        attribute redefines monteCarloRuns = 200;
        attribute redefines seed = 2026;
    }

    // ================================================================ 需求定義
    requirement def PositionAccuracy {
        doc /* 指定星曆情境與估測模式下，蒙地卡羅誤差統計量不得超過上限 */
        subject est : Estimator;
        attribute profile : String;      // P0..P3
        attribute mode : String;         // A / B / C
        attribute metric : String;       // p50_3d | p90_3d | p90_h
        attribute limit : LengthValue;
        attribute minSamples : Integer = 100;
        attribute measured : LengthValue;
        require constraint { measured <= limit }
    }

    requirement def DataBound {
        doc /* 對資料檔裡的量做自動檢查：file 相對 PNT_Starlink；path 以 . 分層，[] 對清單逐項、* 對字典逐值，再以 agg 匯總 */
        attribute file : String;
        attribute path : String;
        attribute agg : String default "value";   // value | max | min | count
        attribute dataUnit : String default "";   // 資料檔裡的單位（換成基準單位後才比較）
        attribute measured : Real;
    }

    // ---------------------------------------------------------------- 效能需求（以結果驗證）
    requirement <'R-PERF-01'> diffAccuracyPredicted : PositionAccuracy {
        doc /* 公開預測星曆（P2）下，差分模式 3D 誤差 P90 ≤ 60 m */
        attribute redefines profile = "P2";
        attribute redefines mode = "C";
        attribute redefines metric = "p90_3d";
        attribute redefines limit = 60 [m];
    }

    requirement <'R-PERF-02'> diffAccuracyPrecise : PositionAccuracy {
        doc /* 精密軌道（P1）下，差分模式 3D 誤差 P90 ≤ 15 m */
        attribute redefines profile = "P1";
        attribute redefines mode = "C";
        attribute redefines metric = "p90_3d";
        attribute redefines limit = 15 [m];
    }

    requirement <'R-PERF-03'> standaloneFloor : PositionAccuracy {
        doc /* 無星曆誤差時，單站估衛星頻偏（B）3D 誤差 P90 ≤ 5 m（演算法本身的下限） */
        attribute redefines profile = "P0";
        attribute redefines mode = "B";
        attribute redefines metric = "p90_3d";
        attribute redefines limit = 5 [m];
    }

    requirement <'R-PERF-04'> standalonePredicted : PositionAccuracy {
        doc /* 目標：不靠基準站，預測星曆（P2）下單站 B 水平誤差 P90 ≤ 100 m */
        attribute redefines profile = "P2";
        attribute redefines mode = "B";
        attribute redefines metric = "p90_h";
        attribute redefines limit = 100 [m];
    }

    // ---------------------------------------------------------------- 設計約束（以參數驗證）
    requirement <'R-DES-01'> dopplerNoiseBudget {
        doc /* 距離率雜訊 1σ ≤ 0.06 m/s（11.45 GHz 時約 2.3 Hz） */
        subject rx : Receiver;
        require constraint { receiver.rangeRateNoise <= 0.06 [m/s] }
    }

    requirement <'R-DES-02'> timeToFix {
        doc /* 單次定位的觀測視窗 ≤ 120 s */
        subject est : Estimator;
        require constraint { estimator.observationWindow <= 2 [min] }
    }

    requirement <'R-DES-03'> baselineLength {
        doc /* 差分基準站與接收端距離 ≤ 50 km */
        require constraint { distance(rover, base) <= 50 [km] }
    }

    requirement <'R-DES-04'> elevationMaskFloor {
        doc /* 仰角遮罩 ≥ 20°，避開低仰角多路徑與遮蔽 */
        subject est : Estimator;
        require constraint { estimator.elevationMask >= 20 }
    }

    // ---------------------------------------------------------------- 資料品質（以 data/selection.json 驗證）
    requirement <'R-DATA-01'> truthAge : DataBound {
        doc /* 真值門檻：每顆 MEME 星曆到視窗結束的星齡 ≤ 2 h */
        attribute redefines file = "data/selection.json";
        attribute redefines path = "satellites[].meme_age_h_at_stop";
        attribute redefines agg = "max";
        attribute redefines dataUnit = "h";
        require constraint { measured <= truthGate.maxMemeAge }
    }

    requirement <'R-DATA-02'> truthSigma : DataBound {
        doc /* 真值門檻：視窗內每顆 MEME 自報 3D 1σ ≤ 20 m */
        attribute redefines file = "data/selection.json";
        attribute redefines path = "satellites[].meme_sigma3d_m";
        attribute redefines agg = "max";
        attribute redefines dataUnit = "m";
        require constraint { measured <= truthGate.maxMemeSigma }
    }

    requirement <'R-DATA-03'> predictionNotFitted : DataBound {
        doc /* 預測門檻：每顆衛星的 SUPGP 與 GP TLE epoch 都早於視窗起點（否則是事後擬合，誤差被低估） */
        attribute redefines file = "data/selection.json";
        attribute redefines path = "satellites[].tle_age_h.*";
        attribute redefines agg = "min";
        attribute redefines dataUnit = "h";
        require constraint { measured >= 0 [h] }
    }

    // ---------------------------------------------------------------- STKER 取代 STK 的等效性（以 stker_export/compare.json 驗證）
    requirement <'R-EQV-01'> stkerAccessEdges : DataBound {
        doc /* STKER 與 STK 的 Access 起訖時間差 ≤ 0.05 s */
        attribute redefines file = "stker_export/compare.json";
        attribute redefines path = "access.edge_s_max";
        attribute redefines dataUnit = "s";
        require constraint { measured <= stkerEquivalence.maxAccessEdgeError }
    }

    requirement <'R-EQV-02'> stkerAccessCount : DataBound {
        doc /* STKER 與 STK 的 Access 區間數逐組相同 */
        attribute redefines file = "stker_export/compare.json";
        attribute redefines path = "access.count_mismatch";
        attribute redefines agg = "count";
        require constraint { measured == 0 }
    }

    requirement <'R-EQV-03'> stkerPropagation : DataBound {
        doc /* STKER 與 STK 的地固位置差擬合成一個常數旋轉（EOP 差異）後，殘差 ≤ 1 cm（傳播一致） */
        attribute redefines file = "stker_export/compare.json";
        attribute redefines path = "rotation.resid_m_max";
        attribute redefines dataUnit = "m";
        require constraint { measured <= stkerEquivalence.maxRotationResidual }
    }

    // ================================================================ 追溯
    satisfy diffAccuracyPredicted by estimator;
    satisfy diffAccuracyPrecise by estimator;
    satisfy standaloneFloor by estimator;
    satisfy standalonePredicted by estimator;
    satisfy dopplerNoiseBudget by receiver;
    satisfy timeToFix by estimator;
    satisfy baselineLength by base;
    satisfy elevationMaskFloor by estimator;
    satisfy truthAge by truthGate;
    satisfy truthSigma by truthGate;
    satisfy predictionNotFitted by truthGate;
    satisfy stkerAccessEdges by stkerEquivalence;
    satisfy stkerAccessCount by stkerEquivalence;
    satisfy stkerPropagation by stkerEquivalence;
}
