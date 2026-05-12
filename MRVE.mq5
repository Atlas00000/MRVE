//+------------------------------------------------------------------+
//|                                                         MRVE.mq5 |
//|                        Mean Reversion + Volume Exhaustion (v1) |
//|                                  Copyright 2026, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "1.00"

#include "Config/Enums.mqh"
#include "Config/Constants.mqh"
#include "Config/Inputs.mqh"
#include "Core/Logger.mqh"
#include "Core/Engine.mqh"

CMRVEEngine ExtEngine;

//+------------------------------------------------------------------+
int OnInit()
  {
   return(ExtEngine.Init());
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   ExtEngine.Deinit();
  }

//+------------------------------------------------------------------+
void OnTick()
  {
   ExtEngine.OnTick();
  }

//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest &request,
                        const MqlTradeResult &result)
  {
   ExtEngine.OnTradeTransaction(trans);
  }

//+------------------------------------------------------------------+
