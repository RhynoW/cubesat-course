// 衛星發射載具系統設計 —— 兩節運載火箭的構型、飛航時序與入軌效能(SysML v2 文字表示法子集,解析器 tools/sysml_lite.py)
//
// 單一來源:結構(組成、變異點)、行為(飛航狀態機)、時間切片(各飛行階段的構型)、參數、權衡變數、需求都只寫在這裡。
// 本檔通過 OMG 官方 SysML v2 Pilot Implementation 的解析與驗證(pilot/pilot_check.py;版本與結果見 pilot/pilot_report.json)。
//   python lv_build.py → 以本模型 + lv_model.py(上升 / 入軌模擬)+ STKER(SimpleAscent、vis-viva)產生 launch_vehicle.html
//
// 載具是教學用的虛構火箭 TLV-2,量級參考公開的小型運載火箭(起飛質量約 13 公噸級);數值全部標 [假設]。
// 出處:SL = spaceport_suborbital/spaceport_analysis.py(旭海座標)、LK = stker/stker/physics/launch.py(導引律與預設值)、
//       CT = cubesat_trade(案例 2)、VC = constellation_trade(案例 3)

package LaunchVehicleDesign {
    private import ScalarValues::*;
    private import ISQ::*;
    private import SI::*;

    // ================================================================ 結構:組成與變異點
    part def LaunchVehicle {
        doc /* 兩節運載火箭:一節、二節(含可替換的真空發動機)、整流罩、酬載堆疊 */
        part stage1 : FirstStage;
        part stage2 : UpperStage;
        part fairing : Fairing;
        part payload : PayloadStack;
    }

    part def FirstStage {
        doc /* 第一節:海平面點火,推進劑用完即熄火(MECO) */
        attribute dryMass : MassValue;
        attribute propellantMass : MassValue;
        attribute thrustVac : ForceValue;
        attribute ispVac : Real;                    // s
        attribute ispSeaLevel : Real;               // s
    }

    part def UpperStage {
        doc /* 第二節:兩次燃燒(SECO-1 入轉移軌道、遠地點圓化 SECO-2);發動機是變異點 */
        part engine : UpperStageEngine;
        attribute dryMass : MassValue;              // 不含發動機
        attribute propellantMass : MassValue;
        attribute engineVariant : String;           // 選定的變體(UpperStageEngine 的 variant 名稱)
    }

    variation part def UpperStageEngine {
        doc /* 二節真空發動機的兩個候選:高比衝低推力(A)vs 高推力低比衝(B) */
        variant part engVacA : VacuumEngine;
        variant part engVacB : VacuumEngine;
    }

    part def VacuumEngine {
        attribute thrustVac : ForceValue;
        attribute ispVac : Real;                    // s
        attribute mass : MassValue;
    }

    part def Fairing {
        doc /* 整流罩:離開稠密大氣後拋棄;拋棄當下的自由分子加熱不得超過酬載的容許值 */
        attribute mass : MassValue;
        attribute maxHeatFlux : Real;               // W/m^2
    }

    part def PayloadStack {
        doc /* 酬載堆疊:分離器 + 案例 3 的火山監測星座(一次發射整個星座) */
        part dispenser : Dispenser;
        part satellites : SatelliteUnit[8];
        attribute satelliteCount : Integer;
        attribute satelliteMass : MassValue;
        attribute dispenserMassPerSat : MassValue;
        attribute maxAxialAccel : AccelerationValue;
    }

    part def Dispenser;
    part def SatelliteUnit;

    part def VehicleAero {
        doc /* 整體氣動與結構限制 */
        attribute diameter : LengthValue;
        attribute dragCoefficient : Real;
        attribute maxDynamicPressure : PressureValue;
    }

    part def Site {
        attribute latitude : Real;                  // deg
        attribute longitude : Real;                 // deg
        attribute height : LengthValue;
    }

    part def GroundStation :> Site {
        attribute minElevation : Real;              // deg
    }

    part def Mission {
        doc /* 目標:太陽同步圓軌道(傾角由高度算出,lv_model.sso_inclination) */
        attribute targetAltitude : LengthValue;
        attribute propellantReserve : MassValue;
    }

    part def Guidance {
        doc /* 導引律:垂直上升 → 踢角 → 重力轉彎 → 二節線性正切律;踢角與正切律端點由 lv_model.optimize 求解 */
        attribute verticalRiseTime : DurationValue;
        attribute stageSepCoast : DurationValue;
        attribute fairingJettisonAltitude : LengthValue;
        attribute minSecoAltitude : LengthValue;
        attribute deployDelay : DurationValue;
    }

    part def TradeVariable {
        doc /* 權衡變數:kind = "variant" 從變異點的變體中選;"range" 為連續範圍 */
        attribute target : String;
        attribute kind : String;
        attribute minimum : Real;
        attribute maximum : Real;
        attribute step : Real;
        attribute subsystem : String;
    }

    part def FiguresOfMerit {
        doc /* 模擬結果(lv_model.py 計算;模型只宣告型別,不給值)。需求約束以 fom.* 引用 */
        attribute propellantMargin : MassValue;
        attribute inclinationDeviation : Real;      // |入軌傾角 − 太陽同步傾角|,deg
        attribute insertionDeviation : LengthValue; // |入軌高度 − 目標高度|
        attribute maxQ : PressureValue;
        attribute maxAccel : AccelerationValue;
        attribute fairingHeatFlux : Real;           // W/m^2
        attribute minElevationEarlyEvents : Real;   // deg
        attribute secoElevation : Real;             // deg
    }

    // ================================================================ 行為:飛航事件與狀態機
    // accept 的觸發型別;名稱與 lv_model.EVENTS 相同(模擬依物理條件產生這些事件)
    item def Liftoff;
    item def PitchKick;
    item def MECO;
    item def StageSep;
    item def FairingJettison;
    item def SECO1;
    item def Apogee;
    item def SECO2;
    item def Deploy;

    state def FlightSequence {
        doc /* 從發射台到酬載部署;每個轉移的觸發事件由 lv_model.simulate 依物理條件產生,事件順序必須與本狀態機一致 */
        attribute elapsedTime : DurationValue;      // 自起飛起算
        attribute stateTime : DurationValue;        // 進入目前狀態後的時間
        attribute altitude : LengthValue;
        attribute apogeeAltitude : LengthValue;     // 目前軌道的兩體遠地點高度
        attribute stage1Propellant : MassValue;     // 一節剩餘推進劑
        entry; then PadHold;
        state PadHold { doc /* 發射台待命 */ }
        state VerticalRise { doc /* 垂直上升,離開發射塔 */ }
        state GravityTurn { doc /* 一節重力轉彎,攻角 0,通過最大動壓 */ }
        state StageSeparation { doc /* 一節熄火、分離、二節點火前滑行 */ }
        state UpperBurnFaired { doc /* 二節燃燒,整流罩仍在 */ }
        state UpperBurn { doc /* 二節燃燒,整流罩已拋棄;線性正切律導引 */ }
        state TransferCoast { doc /* 轉移軌道滑行到遠地點 */ }
        state Circularization { doc /* 遠地點再點火圓化 */ }
        state OrbitCoast { doc /* 目標軌道上等待部署 */ }
        state PayloadDeployed { doc /* 衛星逐顆分離 */ }

        transition first PadHold accept Liftoff then VerticalRise;
        transition first VerticalRise accept PitchKick if elapsedTime >= guidance.verticalRiseTime then GravityTurn;
        transition first GravityTurn accept MECO if stage1Propellant <= 0 [kg] then StageSeparation;
        transition first StageSeparation accept StageSep if stateTime >= guidance.stageSepCoast then UpperBurnFaired;
        transition first UpperBurnFaired accept FairingJettison if altitude >= guidance.fairingJettisonAltitude then UpperBurn;
        transition first UpperBurn accept SECO1 if apogeeAltitude >= mission.targetAltitude then TransferCoast;
        transition first TransferCoast accept Apogee then Circularization;
        transition first Circularization accept SECO2 then OrbitCoast;
        transition first OrbitCoast accept Deploy if stateTime >= guidance.deployDelay then PayloadDeployed;
    }

    // ================================================================ 時間切片:各飛行階段的構型(拋棄節級與整流罩)
    individual part def TLV2Flight :> LaunchVehicle {
        doc /* 一次飛行的個體;時間切片依宣告順序接續,起訖事件對應狀態機的轉移 */
    }

    individual part flight001 : TLV2Flight {
        timeslice fullStack {
            doc /* 起飛到一二節分離:全部零件 */
            ref part :>> stage1;
            ref part :>> stage2;
            ref part :>> fairing;
            ref part :>> payload;
            attribute startEvent = "Liftoff";
            attribute endEvent = "StageSep";
        }
        then timeslice upperWithFairing {
            doc /* 二節點火到整流罩拋棄 */
            ref part :>> stage2;
            ref part :>> fairing;
            ref part :>> payload;
            attribute startEvent = "StageSep";
            attribute endEvent = "FairingJettison";
        }
        then timeslice upperClean {
            doc /* 整流罩拋棄到酬載部署:兩次燃燒與轉移滑行 */
            ref part :>> stage2;
            ref part :>> payload;
            attribute startEvent = "FairingJettison";
            attribute endEvent = "Deploy";
        }
        then timeslice deployed {
            doc /* 衛星分離後各自運行;二節留在軌道上(離軌不在本案例範圍) */
            ref part :>> payload;
            attribute startEvent = "Deploy";
            attribute endEvent = "";
        }
    }

    // ================================================================ 參數值
    part site : Site {
        attribute redefines latitude = 22.175060;                   // SL:44 旭海發射場
        attribute redefines longitude = 120.886395;                 // SL:44
        attribute redefines height = 20 [m];                        // [假設]
    }

    part station : GroundStation {
        attribute redefines latitude = 22.175060;                   // 發射場遙測站(與發射點同址)[假設]
        attribute redefines longitude = 120.886395;
        attribute redefines height = 20 [m];
        attribute redefines minElevation = 5;                       // [假設] 遙測最低仰角
    }

    part stage1 : FirstStage {
        attribute redefines dryMass = 950 [kg];                     // [假設]
        attribute redefines propellantMass = 9250 [kg];             // [假設]
        attribute redefines thrustVac = 224000 [N];                 // [假設] 224 kN
        attribute redefines ispVac = 311;                           // [假設]
        attribute redefines ispSeaLevel = 285;                      // [假設]
    }

    part stage2 : UpperStage {
        attribute redefines dryMass = 215 [kg];                     // [假設]
        attribute redefines propellantMass = 2050 [kg];             // [假設]
        attribute redefines engineVariant = "engVacA";
    }

    part engVacA : VacuumEngine {
        attribute redefines thrustVac = 25800 [N];                  // [假設] 25.8 kN,高比衝、低推力
        attribute redefines ispVac = 343;                           // [假設]
        attribute redefines mass = 35 [kg];                         // [假設]
    }

    part engVacB : VacuumEngine {
        attribute redefines thrustVac = 40000 [N];                  // [假設] 40 kN,高推力、低比衝
        attribute redefines ispVac = 325;                           // [假設]
        attribute redefines mass = 45 [kg];                         // [假設]
    }

    part fairing : Fairing {
        attribute redefines mass = 50 [kg];                         // [假設]
        attribute redefines maxHeatFlux = 1135;                     // [假設] 常用的整流罩拋棄自由分子加熱上限 W/m^2
    }

    part payload : PayloadStack {
        attribute redefines satelliteCount = 8;                     // VC:700 km 滿足重訪需求的最少星座(8/4/2)
        attribute redefines satelliteMass = 9.565 [kg];             // CT 基準總質量(= VC satellite.mass)
        attribute redefines dispenserMassPerSat = 3 [kg];           // [假設] 6U 分離器
        attribute redefines maxAxialAccel = 68.6 [m/s^2];           // [假設] 7 g
    }

    part vehicle : VehicleAero {
        attribute redefines diameter = 1.2 [m];                     // [假設]
        attribute redefines dragCoefficient = 0.4;                  // [假設] 定值,不隨馬赫數變
        attribute redefines maxDynamicPressure = 55000 [Pa];        // [假設] 55 kPa 結構限制
    }

    part mission : Mission {
        attribute redefines targetAltitude = 700 [km];              // VC 基準高度
        attribute redefines propellantReserve = 20 [kg];            // [假設] 約二節推進劑 1%
    }

    part fom : FiguresOfMerit;                                     // 值由 lv_model.py 算出,不寫在模型裡

    part guidance : Guidance {
        attribute redefines verticalRiseTime = 12 [s];              // [假設](LK 預設 16 s)
        attribute redefines stageSepCoast = 6 [s];                  // LK coast_s
        attribute redefines fairingJettisonAltitude = 115 [km];     // [假設]
        attribute redefines minSecoAltitude = 180 [km];             // [假設] 轉移軌道近地段不再進入稠密大氣
        attribute redefines deployDelay = 120 [s];                  // [假設]
    }

    // ---------------------------------------------------------------- 權衡變數
    part <K01> kEngine : TradeVariable {
        attribute redefines target = "stage2.engineVariant";
        attribute redefines kind = "variant";
        attribute redefines subsystem = "二節";
    }
    part <K02> kAltitude : TradeVariable {
        attribute redefines target = "mission.targetAltitude";
        attribute redefines kind = "range";
        attribute redefines minimum = 500;
        attribute redefines maximum = 800;
        attribute redefines step = 25;
        attribute redefines subsystem = "任務";
    }
    part <K03> kSatellites : TradeVariable {
        attribute redefines target = "payload.satelliteCount";
        attribute redefines kind = "range";
        attribute redefines minimum = 1;
        attribute redefines maximum = 16;
        attribute redefines step = 1;
        attribute redefines subsystem = "酬載";
    }
    part <K04> kProp2 : TradeVariable {
        attribute redefines target = "stage2.propellantMass";
        attribute redefines kind = "range";
        attribute redefines minimum = 1600;
        attribute redefines maximum = 2600;
        attribute redefines step = 50;
        attribute redefines subsystem = "二節";
    }
    part <K05> kFairingAlt : TradeVariable {
        attribute redefines target = "guidance.fairingJettisonAltitude";
        attribute redefines kind = "range";
        attribute redefines minimum = 100;
        attribute redefines maximum = 150;
        attribute redefines step = 5;
        attribute redefines subsystem = "整流罩";
    }
    part <K06> kSecoAlt : TradeVariable {
        attribute redefines target = "guidance.minSecoAltitude";
        attribute redefines kind = "range";
        attribute redefines minimum = 150;
        attribute redefines maximum = 320;
        attribute redefines step = 10;
        attribute redefines subsystem = "導引";
    }

    // ================================================================ 需求
    requirement <'R-PERF-01'> payloadToOrbit {
        doc /* 把整個酬載堆疊送入目標太陽同步圓軌道,二節推進劑在保留量之外仍有餘裕 */
        require constraint { fom.propellantMargin >= 0 [kg] }
    }
    requirement <'R-ORB-01'> inclination {
        doc /* 入軌傾角與太陽同步傾角之差 ≤ 0.05° */
        require constraint { fom.inclinationDeviation <= 0.05 }
    }
    requirement <'R-ORB-02'> insertionAltitude {
        doc /* 入軌高度與目標高度之差 ≤ 1 km */
        require constraint { fom.insertionDeviation <= 1 [km] }
    }
    requirement <'R-LOAD-01'> maxQ {
        doc /* 上升段最大動壓不超過結構限制 */
        require constraint { fom.maxQ <= vehicle.maxDynamicPressure }
    }
    requirement <'R-LOAD-02'> axialAccel {
        doc /* 最大軸向加速度不超過酬載容許值(一節熄火前與二節燃燒末段最大) */
        require constraint { fom.maxAccel <= payload.maxAxialAccel }
    }
    requirement <'R-FAIR-01'> fairingHeating {
        doc /* 整流罩拋棄當下的自由分子加熱 ½ρv³ 不超過酬載容許值 */
        require constraint { fom.fairingHeatFlux <= fairing.maxHeatFlux }
    }
    requirement <'R-TTC-01'> earlyEventsVisible {
        doc /* 一二節分離與整流罩拋棄須在發射場遙測站可見(仰角 ≥ 最低仰角) */
        require constraint { fom.minElevationEarlyEvents >= station.minElevation }
    }
    requirement <'R-TTC-02'> secoVisible {
        doc /* 二節第一次熄火(SECO-1)須在發射場遙測站可見,確認轉移軌道後才進入長滑行 */
        require constraint { fom.secoElevation >= station.minElevation }
    }

    // ================================================================ 追溯
    satisfy payloadToOrbit by stage2;
    satisfy inclination by guidance;
    satisfy insertionAltitude by guidance;
    satisfy maxQ by vehicle;
    satisfy axialAccel by stage2;
    satisfy fairingHeating by fairing;
    satisfy earlyEventsVisible by station;
    satisfy secoVisible by station;
}
