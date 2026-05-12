//+------------------------------------------------------------------+
//| RiskManager.mqh                                                  |
//| Lots, ATR SL/TP, spread / margin guards                          |
//+------------------------------------------------------------------+
#ifndef MRVE_RISK_RISKMANAGER_MQH
#define MRVE_RISK_RISKMANAGER_MQH

#include "../Config/Inputs.mqh"
#include "../Core/Logger.mqh"

ENUM_ORDER_TYPE_FILLING MRVE_SelectFillingForCheck(const string sym)
  {
   const long fm=SymbolInfoInteger(sym,SYMBOL_FILLING_MODE);
   if((fm & SYMBOL_FILLING_FOK)==SYMBOL_FILLING_FOK)
      return(ORDER_FILLING_FOK);
   if((fm & SYMBOL_FILLING_IOC)==SYMBOL_FILLING_IOC)
      return(ORDER_FILLING_IOC);
   return(ORDER_FILLING_RETURN);
  }

bool MRVE_NormalizeVolume(const string sym,double &lots,string &reason)
  {
   reason="";
   const double vmin=SymbolInfoDouble(sym,SYMBOL_VOLUME_MIN);
   const double vmax=SymbolInfoDouble(sym,SYMBOL_VOLUME_MAX);
   const double vstep=SymbolInfoDouble(sym,SYMBOL_VOLUME_STEP);
   if(vstep<=0.0)
     {
      reason="bad SYMBOL_VOLUME_STEP";
      return(false);
     }
   lots=MathFloor((lots-vmin)/vstep+1e-12)*vstep+vmin;
   if(lots<vmin-1e-12)
     {
      reason="lots below min";
      return(false);
     }
   if(lots>vmax+1e-12)
      lots=vmax;
   return(true);
  }

bool MRVE_CalcLotsForRisk(const string sym,
                          const double risk_percent,
                          const double sl_dist_price,
                          double &out_lots,
                          string &reason)
  {
   reason="";
   out_lots=0.0;
   if(sl_dist_price<=0.0)
     {
      reason="sl distance zero";
      return(false);
     }
   const double tick_size=SymbolInfoDouble(sym,SYMBOL_TRADE_TICK_SIZE);
   const double tick_value=SymbolInfoDouble(sym,SYMBOL_TRADE_TICK_VALUE);
   if(tick_size<=0.0 || tick_value<=0.0)
     {
      reason="tick size/value";
      return(false);
     }
   const double ticks=sl_dist_price/tick_size;
   const double loss_per_lot=ticks*tick_value;
   if(loss_per_lot<=0.0)
     {
      reason="loss per lot";
      return(false);
     }
   const double equity=AccountInfoDouble(ACCOUNT_EQUITY);
   const double risk_money=equity*(risk_percent/100.0);
   out_lots=risk_money/loss_per_lot;
   return(MRVE_NormalizeVolume(sym,out_lots,reason));
  }

bool MRVE_SpreadOK(const string sym,string &reason)
  {
   reason="";
   if(InpMaxSpreadPoints<=0)
      return(true);
   const int spread_pts=(int)SymbolInfoInteger(sym,SYMBOL_SPREAD);
   if(spread_pts>InpMaxSpreadPoints)
     {
      reason=StringFormat("spread %d > max %d",spread_pts,InpMaxSpreadPoints);
      return(false);
     }
   return(true);
  }

bool MRVE_FreeMarginOK(const string sym,string &reason)
  {
   reason="";
   if(InpMinFreeMarginMoney<=0.0)
      return(true);
   const double fm=AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   if(fm<InpMinFreeMarginMoney)
     {
      reason=StringFormat("free margin %.2f < %.2f",fm,InpMinFreeMarginMoney);
      return(false);
     }
   return(true);
  }

bool MRVE_EquityOK(string &reason)
  {
   reason="";
   if(!InpUseEquityGuard || InpMinEquityMoney<=0.0)
      return(true);
   const double eq=AccountInfoDouble(ACCOUNT_EQUITY);
   if(eq<InpMinEquityMoney)
     {
      reason=StringFormat("equity %.2f < %.2f",eq,InpMinEquityMoney);
      return(false);
     }
   return(true);
  }

bool MRVE_ComputeAtrStops(const string sym,
                          const ENUM_TIMEFRAMES tf,
                          const int atr_handle,
                          const ENUM_ORDER_TYPE dir,
                          const double entry_price,
                          double &out_sl,
                          double &out_tp,
                          string &reason)
  {
   reason="";
   out_sl=0.0;
   out_tp=0.0;
   double atr[1];
   if(CopyBuffer(atr_handle,0,1,1,atr)!=1)
     {
      reason="ATR buffer";
      return(false);
     }
   const double pt=SymbolInfoDouble(sym,SYMBOL_POINT);
   double sl_dist=atr[0]*InpATRSlMult;
   const double min_d=InpMinSlPoints*pt;
   const double max_d=InpMaxSlPoints*pt;
   sl_dist=MathMax(sl_dist,min_d);
   sl_dist=MathMin(sl_dist,max_d);
   double tp_dist=atr[0]*InpATRTpMult;
   if(InpUseRRForTP)
      tp_dist=sl_dist*InpRiskReward;

   const long stops_level=SymbolInfoInteger(sym,SYMBOL_TRADE_STOPS_LEVEL);
   const double min_off=(double)stops_level*pt;

   if(dir==ORDER_TYPE_BUY)
     {
      out_sl=entry_price-sl_dist;
      out_tp=entry_price+tp_dist;
      if(entry_price-out_sl<min_off)
         out_sl=entry_price-min_off;
      if(out_tp-entry_price<min_off)
         out_tp=entry_price+min_off;
     }
   else
     {
      out_sl=entry_price+sl_dist;
      out_tp=entry_price-tp_dist;
      if(out_sl-entry_price<min_off)
         out_sl=entry_price+min_off;
      if(entry_price-out_tp<min_off)
         out_tp=entry_price-min_off;
     }

   return(true);
  }

bool MRVE_OrderCheckMargin(const string sym,
                           const ENUM_ORDER_TYPE type,
                           const double lots,
                           const double price,
                           const double sl,
                           const double tp,
                           string &reason)
  {
   reason="";
   MqlTradeRequest rq;
   ZeroMemory(rq);
   rq.action=TRADE_ACTION_DEAL;
   rq.symbol=sym;
   rq.volume=lots;
   rq.type=type;
   rq.price=price;
   rq.sl=sl;
   rq.tp=tp;
   rq.deviation=InpMaxDeviationPoints;
   rq.type_filling=MRVE_SelectFillingForCheck(sym);
   rq.type_time=ORDER_TIME_GTC;
   MqlTradeCheckResult cr;
   ZeroMemory(cr);
   if(!OrderCheck(rq,cr))
     {
      reason=StringFormat("OrderCheck false retcode=%d",cr.retcode);
      return(false);
     }
   if(cr.retcode!=0)
     {
      reason=StringFormat("OrderCheck retcode=%d comment=%s",cr.retcode,cr.comment);
      return(false);
     }
   return(true);
  }

#endif // MRVE_RISK_RISKMANAGER_MQH
