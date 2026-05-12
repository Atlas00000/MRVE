//+------------------------------------------------------------------+
//| Engine.mqh                                                       |
//| Orchestrates new-bar pipeline                                    |
//+------------------------------------------------------------------+
#ifndef MRVE_CORE_ENGINE_MQH
#define MRVE_CORE_ENGINE_MQH

#include <Trade/Trade.mqh>
#include "../Config/Inputs.mqh"
#include "../Config/Constants.mqh"
#include "../Core/Logger.mqh"
#include "../Core/StateManager.mqh"
#include "../Core/TradeExecutor.mqh"
#include "../Signals/SignalEngine.mqh"
#include "../Risk/RiskManager.mqh"

class CMRVEEngine
  {
private:
   CTrade         m_trade;
   CMRVEState     m_state;
   datetime       m_last_bar0_time;
   int            m_hRSI;
   int            m_hATR;
   int            m_hEMAFast;
   int            m_hEMAHtf;

   string         DiagLine(const MRVE_SignalDiag &d,const bool for_long) const
     {
      if(for_long)
         return(StringFormat("LONG gates T=%d V=%d R=%d X=%d C=%d",
                             (int)d.trend_long_ok,(int)d.vwap_long_ok,(int)d.rsi_long_ok,
                             (int)d.vol_climax_ok,(int)d.confirm_long_ok));
      return(StringFormat("SHORT gates T=%d V=%d R=%d X=%d C=%d",
                          (int)d.trend_short_ok,(int)d.vwap_short_ok,(int)d.rsi_short_ok,
                          (int)d.vol_climax_ok,(int)d.confirm_short_ok));
     }

public:
   CMRVEEngine():m_last_bar0_time(0),m_hRSI(INVALID_HANDLE),m_hATR(INVALID_HANDLE),
                m_hEMAFast(INVALID_HANDLE),m_hEMAHtf(INVALID_HANDLE) {}

   int Init()
     {
      m_last_bar0_time=0;
      m_trade.SetExpertMagicNumber((int)InpMagicNumber);
      m_state.RebuildFromMarket(_Symbol,InpMagicNumber);
      m_state.LoadLastDealFromHistory(_Symbol,InpMagicNumber);

      m_hRSI=iRSI(_Symbol,_Period,InpRSIPeriod,PRICE_CLOSE);
      m_hATR=iATR(_Symbol,_Period,InpATRPeriod);
      m_hEMAFast=iMA(_Symbol,_Period,InpEMAFastPeriod,0,MODE_EMA,PRICE_CLOSE);
      m_hEMAHtf=iMA(_Symbol,InpTrendFilterTF,InpTrendEMAPeriod,0,MODE_EMA,PRICE_CLOSE);
      if(m_hRSI==INVALID_HANDLE || m_hATR==INVALID_HANDLE ||
         m_hEMAFast==INVALID_HANDLE || m_hEMAHtf==INVALID_HANDLE)
        {
         MRVE_Log(MRVE_LOG_ERROR,"indicator init failed");
         return(INIT_FAILED);
        }
      MRVE_Log(MRVE_LOG_INFO,"MRVE engine initialized");
      return(INIT_SUCCEEDED);
     }

   void Deinit()
     {
      if(m_hRSI!=INVALID_HANDLE) IndicatorRelease(m_hRSI);
      if(m_hATR!=INVALID_HANDLE) IndicatorRelease(m_hATR);
      if(m_hEMAFast!=INVALID_HANDLE) IndicatorRelease(m_hEMAFast);
      if(m_hEMAHtf!=INVALID_HANDLE) IndicatorRelease(m_hEMAHtf);
      m_hRSI=m_hATR=m_hEMAFast=m_hEMAHtf=INVALID_HANDLE;
     }

   void OnTradeTransaction(const MqlTradeTransaction &trans)
     {
      if(trans.type!=TRADE_TRANSACTION_DEAL_ADD)
         return;
      const ulong deal=trans.deal;
      if(deal==0)
         return;
      if(!HistoryDealSelect(deal))
         return;
      if(HistoryDealGetString(deal,DEAL_SYMBOL)!=_Symbol)
         return;
      if((ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=InpMagicNumber)
         return;
      const datetime t=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
      m_state.SetLastDealTime(t);
     }

   void OnTick()
     {
      const datetime t0=iTime(_Symbol,_Period,0);
      if(t0==0)
         return;
      if(t0==m_last_bar0_time)
         return;
      m_last_bar0_time=t0;

      MRVE_Log(MRVE_LOG_INFO,"new bar (closed bar is shift=1)");

      m_state.RefreshCounts(_Symbol,InpMagicNumber);

      MRVE_SignalDiag d;
      if(!MRVE_EvaluateSignals(_Symbol,(ENUM_TIMEFRAMES)_Period,m_hRSI,m_hEMAFast,m_hEMAHtf,d))
        {
         MRVE_Log(MRVE_LOG_DEBUG,StringFormat("signal eval skip: %s",d.trace));
         return;
        }

      string r="";
      if(!MRVE_EquityOK(r))
        {
         MRVE_Log(MRVE_LOG_INFO,StringFormat("no trade: equity %s",r));
         return;
        }
      if(!MRVE_SpreadOK(_Symbol,r))
        {
         MRVE_Log(MRVE_LOG_INFO,StringFormat("no trade: spread %s",r));
         return;
        }
      if(!MRVE_FreeMarginOK(_Symbol,r))
        {
         MRVE_Log(MRVE_LOG_INFO,StringFormat("no trade: margin %s",r));
         return;
        }

      if(d.long_ok && d.short_ok)
        {
         MRVE_Log(MRVE_LOG_INFO,"no trade: long and short both true");
         return;
        }
      if(!d.long_ok && !d.short_ok)
        {
         MRVE_Log(MRVE_LOG_INFO,StringFormat("no trade: %s | %s",DiagLine(d,true),DiagLine(d,false)));
         return;
        }

      if(!MRVE_CooldownElapsed(m_state.LastDealTime(),InpCooldownSeconds))
        {
         MRVE_Log(MRVE_LOG_INFO,"no trade: cooldown");
         return;
        }

      const bool want_long=d.long_ok;
      if(!MRVE_TradeLimitsOK(m_state,want_long,r))
        {
         MRVE_Log(MRVE_LOG_INFO,StringFormat("no trade: limits %s",r));
         return;
        }

      const ENUM_ORDER_TYPE dir=(want_long?ORDER_TYPE_BUY:ORDER_TYPE_SELL);
      const double entry=(want_long?SymbolInfoDouble(_Symbol,SYMBOL_ASK):SymbolInfoDouble(_Symbol,SYMBOL_BID));

      double sl=0.0,tp=0.0;
      if(!MRVE_ComputeAtrStops(_Symbol,(ENUM_TIMEFRAMES)_Period,m_hATR,dir,entry,sl,tp,r))
        {
         MRVE_Log(MRVE_LOG_INFO,StringFormat("no trade: stops %s",r));
         return;
        }

      double lots=InpFixedLots;
      if(InpUseRiskPercent)
        {
         const double sl_dist=MathAbs(entry-sl);
         if(!MRVE_CalcLotsForRisk(_Symbol,InpRiskPercent,sl_dist,lots,r))
           {
            MRVE_Log(MRVE_LOG_INFO,StringFormat("no trade: lot risk %s",r));
            return;
           }
        }
      else
        {
         if(!MRVE_NormalizeVolume(_Symbol,lots,r))
           {
            MRVE_Log(MRVE_LOG_INFO,StringFormat("no trade: lot norm %s",r));
            return;
           }
        }

      if(!MRVE_OrderCheckMargin(_Symbol,dir,lots,entry,sl,tp,r))
        {
         MRVE_Log(MRVE_LOG_INFO,StringFormat("no trade: OrderCheck %s",r));
         return;
        }

      if(!InpAllowLiveOrders)
        {
         MRVE_Log(MRVE_LOG_INFO,StringFormat("DRY RUN %s lots=%.2f entry=%.5f SL=%.5f TP=%.5f",
                                              EnumToString(dir),lots,entry,sl,tp));
         return;
        }

      string err="";
      if(!MRVE_OpenMarket(m_trade,_Symbol,InpMagicNumber,dir,lots,sl,tp,err))
         MRVE_Log(MRVE_LOG_ERROR,StringFormat("order failed: %s",err));
      else
         MRVE_Log(MRVE_LOG_INFO,StringFormat("order ok %s lots=%.2f SL=%.5f TP=%.5f",
                                              EnumToString(dir),lots,sl,tp));
     }
  };

#endif // MRVE_CORE_ENGINE_MQH
