//+------------------------------------------------------------------+
//| SignalEngine.mqh                                                 |
//| v1 stack per concept.md (new-bar shift=1)                      |
//+------------------------------------------------------------------+
#ifndef MRVE_SIGNALS_SIGNALENGINE_MQH
#define MRVE_SIGNALS_SIGNALENGINE_MQH

#include "../Config/Inputs.mqh"
#include "../Utils/VwapCalc.mqh"

struct MRVE_SignalDiag
  {
   bool              trend_long_ok;
   bool              trend_short_ok;
   bool              vwap_long_ok;
   bool              vwap_short_ok;
   bool              rsi_long_ok;
   bool              rsi_short_ok;
   bool              vol_climax_ok;
   bool              confirm_long_ok;
   bool              confirm_short_ok;
   bool              long_ok;
   bool              short_ok;
   string            trace;
  };

bool MRVE_ConfirmationBull(const MqlRates &r)
  {
   if(r.high<=r.low)
      return(false);
   if(r.close<=r.open)
      return(false);
   const double rng=r.high-r.low;
   const double pos=(r.close-r.low)/rng;
   return(pos>=0.70);
  }

bool MRVE_ConfirmationBear(const MqlRates &r)
  {
   if(r.high<=r.low)
      return(false);
   if(r.close>=r.open)
      return(false);
   const double rng=r.high-r.low;
   const double pos=(r.close-r.low)/rng;
   return(pos<=0.30);
  }

bool MRVE_AverageVolume(const string sym,const ENUM_TIMEFRAMES tf,const int center_shift,
                        const int lookback,double &out_avg)
  {
   out_avg=0.0;
   if(lookback<=0)
      return(false);
   double sum=0.0;
   for(int i=0;i<lookback;i++)
     {
      const int sh=center_shift+1+i;
      sum+=(double)iVolume(sym,tf,sh);
     }
   out_avg=sum/(double)lookback;
   return(true);
  }

bool MRVE_EvaluateSignals(const string sym,
                          const ENUM_TIMEFRAMES chart_tf,
                          const int rsi_handle,
                          const int ema_fast_handle,
                          const int ema_htf_handle,
                          MRVE_SignalDiag &d)
  {
   ZeroMemory(d);
   d.trace="";
   const int sig=1;
   const int need=InpTrendEMAPeriod+5;
   if(iBars(sym,chart_tf)<need || iBars(sym,InpTrendFilterTF)<need)
     {
      d.trace="not enough bars";
      return(false);
     }

   MqlRates rc[];
   if(CopyRates(sym,chart_tf,sig,1,rc)!=1)
     {
      d.trace="CopyRates chart failed";
      return(false);
     }

   const double pt=SymbolInfoDouble(sym,SYMBOL_POINT);
   const double vwap_dev=InpVwapDeviationPoints*pt;

   double vwap=0.0;
   if(!MRVE_ComputeVWAPAtShift(sym,chart_tf,sig,InpVwapResetMode,
                               InpSessionStartHour,InpSessionStartMinute,InpServerTimeOffsetSec,
                               vwap))
     {
      d.trace="VWAP compute failed";
      return(false);
     }

   double rsi[1];
   if(CopyBuffer(rsi_handle,0,sig,1,rsi)!=1)
     {
      d.trace="RSI buffer failed";
      return(false);
     }

   double ema_fast[1];
   if(CopyBuffer(ema_fast_handle,0,sig,1,ema_fast)!=1)
     {
      d.trace="EMA fast buffer failed";
      return(false);
     }

   const datetime t_sig=rc[0].time;
   const int h0=iBarShift(sym,InpTrendFilterTF,t_sig,false);
   if(h0<0)
     {
      d.trace="HTF iBarShift failed";
      return(false);
     }
   const int h_closed=h0+1;
   if(h_closed>=iBars(sym,InpTrendFilterTF))
     {
      d.trace="HTF closed shift OOR";
      return(false);
     }

   double htf_close[1];
   if(CopyClose(sym,InpTrendFilterTF,h_closed,1,htf_close)!=1)
     {
      d.trace="HTF close failed";
      return(false);
     }

   double ema_htf[1];
   if(CopyBuffer(ema_htf_handle,0,h_closed,1,ema_htf)!=1)
     {
      d.trace="HTF EMA buffer failed";
      return(false);
     }

   d.trend_long_ok=(htf_close[0]>ema_htf[0]);
   d.trend_short_ok=(htf_close[0]<ema_htf[0]);

   const double c=rc[0].close;
   d.vwap_long_ok=(vwap-c>=vwap_dev);
   d.vwap_short_ok=(c-vwap>=vwap_dev);

   d.rsi_long_ok=(rsi[0]<(double)InpRSILongMax);
   d.rsi_short_ok=(rsi[0]>(double)InpRSIShortMin);

   double vol_avg=0.0;
   if(!MRVE_AverageVolume(sym,chart_tf,sig,InpVolumeAvgBars,vol_avg) || vol_avg<=0.0)
     {
      d.trace="volume avg failed";
      return(false);
     }
   const double vcur=(double)iVolume(sym,chart_tf,sig);
   d.vol_climax_ok=(vcur>vol_avg*InpVolumeClimaxMult);

   const bool bull_c=MRVE_ConfirmationBull(rc[0]);
   const bool bear_c=MRVE_ConfirmationBear(rc[0]);
   d.confirm_long_ok=((c>ema_fast[0]) || bull_c);
   d.confirm_short_ok=((c<ema_fast[0]) || bear_c);

   d.long_ok=(d.trend_long_ok && d.vwap_long_ok && d.rsi_long_ok && d.vol_climax_ok && d.confirm_long_ok);
   d.short_ok=(d.trend_short_ok && d.vwap_short_ok && d.rsi_short_ok && d.vol_climax_ok && d.confirm_short_ok);

   d.trace=StringFormat("L[T%d V%d R%d X%d C%d] S[T%d V%d R%d X%d C%d]",
                        (int)d.trend_long_ok,(int)d.vwap_long_ok,(int)d.rsi_long_ok,(int)d.vol_climax_ok,(int)d.confirm_long_ok,
                        (int)d.trend_short_ok,(int)d.vwap_short_ok,(int)d.rsi_short_ok,(int)d.vol_climax_ok,(int)d.confirm_short_ok);
   return(true);
  }

#endif // MRVE_SIGNALS_SIGNALENGINE_MQH
