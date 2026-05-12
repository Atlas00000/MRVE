//+------------------------------------------------------------------+
//| Logger.mqh                                                       |
//+------------------------------------------------------------------+
#ifndef MRVE_CORE_LOGGER_MQH
#define MRVE_CORE_LOGGER_MQH

#include "../Config/Enums.mqh"
#include "../Config/Inputs.mqh"

string MRVE_TfTag(const ENUM_TIMEFRAMES tf)
  {
   return(EnumToString(tf));
  }

void MRVE_Log(const ENUM_MRVE_LOG_LEVEL level,const string message)
  {
   if(level>InpLogLevel)
      return;
   string L="?";
   if(level==MRVE_LOG_ERROR) L="ERROR";
   else if(level==MRVE_LOG_INFO) L="INFO";
   else if(level==MRVE_LOG_DEBUG) L="DEBUG";
   else if(level==MRVE_LOG_TRACE) L="TRACE";
   const string sym=_Symbol;
   const string tf=MRVE_TfTag((ENUM_TIMEFRAMES)_Period);
   PrintFormat("[MRVE][%s][%s][%s] %s",sym,tf,L,message);
  }

#endif // MRVE_CORE_LOGGER_MQH
