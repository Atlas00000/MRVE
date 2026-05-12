//+------------------------------------------------------------------+
//| TradeExecutor.mqh                                                |
//+------------------------------------------------------------------+
#ifndef MRVE_CORE_TRADEEXECUTOR_MQH
#define MRVE_CORE_TRADEEXECUTOR_MQH

#include <Trade/Trade.mqh>
#include "../Config/Inputs.mqh"
#include "../Config/Constants.mqh"
#include "../Core/Logger.mqh"

ENUM_ORDER_TYPE_FILLING MRVE_SelectFilling(const string sym)
  {
   const long fm=SymbolInfoInteger(sym,SYMBOL_FILLING_MODE);
   if((fm & SYMBOL_FILLING_FOK)==SYMBOL_FILLING_FOK)
      return(ORDER_FILLING_FOK);
   if((fm & SYMBOL_FILLING_IOC)==SYMBOL_FILLING_IOC)
      return(ORDER_FILLING_IOC);
   return(ORDER_FILLING_RETURN);
  }

bool MRVE_OpenMarket(CTrade &trade,
                     const string sym,
                     const ulong magic,
                     const ENUM_ORDER_TYPE type,
                     const double lots,
                     const double sl,
                     const double tp,
                     string &err)
  {
   err="";
   trade.SetExpertMagicNumber((int)magic);
   trade.SetDeviationInPoints(InpMaxDeviationPoints);
   trade.SetTypeFilling(MRVE_SelectFilling(sym));

   const int tries=MathMax(1,MathMin(5,InpOrderRetries));
   bool ok=false;
   for(int k=0;k<tries;k++)
     {
      if(type==ORDER_TYPE_BUY)
        {
         const double ask=SymbolInfoDouble(sym,SYMBOL_ASK);
         ok=trade.Buy(lots,sym,ask,sl,tp,MRVE_COMMENT_BUY);
        }
      else
        {
         const double bid=SymbolInfoDouble(sym,SYMBOL_BID);
         ok=trade.Sell(lots,sym,bid,sl,tp,MRVE_COMMENT_SELL);
        }
      if(ok)
         return(true);
      err=StringFormat("retcode=%d (%s)",trade.ResultRetcode(),trade.ResultRetcodeDescription());
      const uint rc=trade.ResultRetcode();
      if(rc==TRADE_RETCODE_REQUOTE || rc==TRADE_RETCODE_PRICE_OFF || rc==TRADE_RETCODE_CONNECTION ||
         rc==TRADE_RETCODE_TIMEOUT || rc==TRADE_RETCODE_TOO_MANY_REQUESTS)
         continue;
      break;
     }
   return(false);
  }

#endif // MRVE_CORE_TRADEEXECUTOR_MQH
