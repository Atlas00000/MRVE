//+------------------------------------------------------------------+
//| Enums.mqh                                                        |
//| MRVE Phase 1                                                     |
//+------------------------------------------------------------------+
#ifndef MRVE_CONFIG_ENUMS_MQH
#define MRVE_CONFIG_ENUMS_MQH

enum ENUM_MRVE_LOG_LEVEL
  {
   MRVE_LOG_ERROR = 0,
   MRVE_LOG_INFO  = 1,
   MRVE_LOG_DEBUG = 2,
   MRVE_LOG_TRACE = 3
  };

/// VWAP anchor mode (see concept.md)
enum ENUM_MRVE_VWAP_RESET
  {
   MRVE_VWAP_FX_DAILY = 0,   // broker calendar day (00:00 server day bucket)
   MRVE_VWAP_SESSION  = 1,   // SessionStartHour/Minute (+ optional offset)
   MRVE_VWAP_WEEKLY   = 2    // Monday 00:00 server week bucket
  };

enum ENUM_MRVE_TRADE_DIR
  {
   MRVE_TRADE_BOTH = 0,
   MRVE_TRADE_BUY  = 1,
   MRVE_TRADE_SELL = 2
  };

#endif // MRVE_CONFIG_ENUMS_MQH
