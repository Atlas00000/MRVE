//+------------------------------------------------------------------+
//| StateManager.mqh                                                 |
//+------------------------------------------------------------------+
#ifndef MRVE_CORE_STATEMANAGER_MQH
#define MRVE_CORE_STATEMANAGER_MQH

#include "../Config/Inputs.mqh"

class CMRVEState
  {
private:
   int      m_buy;
   int      m_sell;
   datetime m_last_deal_time;

public:
   CMRVEState():m_buy(0),m_sell(0),m_last_deal_time(0) {}

   void RebuildFromMarket(const string sym,const ulong magic)
     {
      m_buy=0;
      m_sell=0;
      const int total=PositionsTotal();
      for(int i=total-1;i>=0;i--)
        {
         if(!PositionGetTicket(i))
            continue;
         if(PositionGetString(POSITION_SYMBOL)!=sym)
            continue;
         if((ulong)PositionGetInteger(POSITION_MAGIC)!=magic)
            continue;
         const long typ=PositionGetInteger(POSITION_TYPE);
         if(typ==POSITION_TYPE_BUY)
            m_buy++;
         else if(typ==POSITION_TYPE_SELL)
            m_sell++;
        }
     }

   void SetLastDealTime(const datetime t) { m_last_deal_time=t; }
   datetime LastDealTime() const { return(m_last_deal_time); }

   int BuyCount() const { return(m_buy); }
   int SellCount() const { return(m_sell); }

   void RefreshCounts(const string sym,const ulong magic)
     {
      RebuildFromMarket(sym,magic);
     }

   void LoadLastDealFromHistory(const string sym,const ulong magic)
     {
      datetime newest=m_last_deal_time;
      if(!HistorySelect(0,TimeCurrent()))
         return;
      const int n=HistoryDealsTotal();
      for(int i=0;i<n;i++)
        {
         const ulong deal=HistoryDealGetTicket(i);
         if(deal==0)
            continue;
         if(HistoryDealGetString(deal,DEAL_SYMBOL)!=sym)
            continue;
         if((ulong)HistoryDealGetInteger(deal,DEAL_MAGIC)!=magic)
            continue;
         const datetime t=(datetime)HistoryDealGetInteger(deal,DEAL_TIME);
         if(t>newest)
            newest=t;
        }
      if(newest>m_last_deal_time)
         m_last_deal_time=newest;
     }
  };

bool MRVE_CooldownElapsed(const datetime last_deal,const int cooldown_sec)
  {
   if(cooldown_sec<=0)
      return(true);
   if(last_deal==0)
      return(true);
   return((TimeCurrent()-last_deal)>=cooldown_sec);
  }

bool MRVE_TradeLimitsOK(const CMRVEState &st,
                        const bool want_long,
                        string &reason)
  {
   reason="";
   if(st.BuyCount()+st.SellCount()>=InpMaxTotalTrades)
     {
      reason="max total trades";
      return(false);
     }
   if(want_long)
     {
      if(InpTradeDirection==MRVE_TRADE_SELL)
        {
         reason="buy disabled";
         return(false);
        }
      if(st.BuyCount()>=InpMaxBuyTrades)
        {
         reason="max buy trades";
         return(false);
        }
     }
   else
     {
      if(InpTradeDirection==MRVE_TRADE_BUY)
        {
         reason="sell disabled";
         return(false);
        }
      if(st.SellCount()>=InpMaxSellTrades)
        {
         reason="max sell trades";
         return(false);
        }
     }
   return(true);
  }

#endif // MRVE_CORE_STATEMANAGER_MQH
