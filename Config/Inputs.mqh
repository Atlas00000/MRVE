//+------------------------------------------------------------------+
//| Inputs.mqh                                                       |
//| All Phase 1 inputs (single symbol / chart)                      |
//+------------------------------------------------------------------+
#ifndef MRVE_CONFIG_INPUTS_MQH
#define MRVE_CONFIG_INPUTS_MQH

#include "Enums.mqh"

input group "MRVE — General"
input ulong             InpMagicNumber           = 26051226;
input ENUM_MRVE_LOG_LEVEL InpLogLevel          = MRVE_LOG_INFO;
input bool              InpAllowLiveOrders     = true;   // default on; set false for signal-only / dry run

input group "MRVE — Risk & sizing"
input bool              InpUseRiskPercent      = false;
input double            InpFixedLots          = 0.01;
input double            InpRiskPercent        = 1.0;     // % of equity if InpUseRiskPercent
input int               InpMaxDeviationPoints = 30;
input int               InpMaxSpreadPoints    = 80;    // 0 = disabled; slightly wider for M1/M5 tester noise
input double            InpMinFreeMarginMoney = 0.0;   // 0 = disabled; else block if free margin below

input group "MRVE — Trade limits"
input int               InpCooldownSeconds      = 15;    // global; lower for M1/M5 to allow more samples
input int               InpMaxTotalTrades     = 3;
input int               InpMaxBuyTrades       = 1;
input int               InpMaxSellTrades      = 1;
input ENUM_MRVE_TRADE_DIR InpTradeDirection    = MRVE_TRADE_BOTH;

input group "MRVE — Equity guard"
input bool              InpUseEquityGuard      = false;
input double            InpMinEquityMoney      = 0.0;   // block new entries if equity below

input group "MRVE — Indicators (chart TF) [defaults looser for M1/M5 data]"
input int               InpRSIPeriod           = 14;
input int               InpRSILongMax          = 42;   // was 30; wider exhaustion zone → more long setups
input int               InpRSIShortMin         = 58;   // was 70; wider exhaustion zone → more short setups
input int               InpATRPeriod          = 14;
input int               InpEMAFastPeriod      = 13;   // was 20; faster reclaim / more OR-path hits
input int               InpVolumeAvgBars      = 12;   // was 20; shorter avg → volume climax triggers more often
input double            InpVolumeClimaxMult   = 1.35; // was 2.0; lower mult → more climax passes (more trades)

input group "MRVE — HTF trend [M1/M5: faster HTF = more bars align with trend]"
input ENUM_TIMEFRAMES   InpTrendFilterTF       = PERIOD_M15;
input int               InpTrendEMAPeriod     = 100;  // was 200 on H1; M15+100 = more permissive filter

input group "MRVE — VWAP"
input ENUM_MRVE_VWAP_RESET InpVwapResetMode    = MRVE_VWAP_FX_DAILY;
input int               InpSessionStartHour    = 9;
input int               InpSessionStartMinute  = 30;
input int               InpServerTimeOffsetSec = 0;      // added to server time for session logic
input int               InpVwapDeviationPoints = 8;    // was 20; smaller min distance → more VWAP deviation hits on M1/M5

input group "MRVE — Stops (ATR) [tighter for small TF bar scale]"
input double            InpATRSlMult           = 1.15; // was 1.5; SL closer to ATR on noisy M1/M5
input double            InpATRTpMult           = 1.6; // was 2.0
input int               InpMinSlPoints         = 45;   // was 100; lower floor so OrderCheck passes more on M1/M5
input int               InpMaxSlPoints         = 3000;  // cap
input bool              InpUseRRForTP          = false; // if true: TP distance = SL dist * InpRiskReward
input double            InpRiskReward          = 2.0;

input group "MRVE — Retries"
input int               InpOrderRetries        = 3;

#endif // MRVE_CONFIG_INPUTS_MQH
