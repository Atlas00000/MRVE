//+------------------------------------------------------------------+
//| VwapCalc.mqh                                                     |
//| Session / daily / weekly anchored VWAP (tick volume)            |
//+------------------------------------------------------------------+
#ifndef MRVE_UTILS_VWAPCALC_MQH
#define MRVE_UTILS_VWAPCALC_MQH

#include "../Config/Enums.mqh"

double MRVE_TypicalPrice(const double h,const double l,const double c)
  {
   return((h+l+c)/3.0);
  }

datetime MRVE_BrokerDayStart(const datetime t)
  {
   MqlDateTime dt;
   TimeToStruct(t,dt);
   dt.hour=0;
   dt.min=0;
   dt.sec=0;
   return(StructToTime(dt));
  }

datetime MRVE_MondayWeekStart(const datetime t)
  {
   MqlDateTime dt;
   TimeToStruct(t,dt);
   const int dow=dt.day_of_week; // 0=Sun .. 6=Sat in MQL5
   int days_back;
   if(dow==0)
      days_back=6;
   else
      days_back=dow-1;
   datetime mid=t-(days_back*86400);
   TimeToStruct(mid,dt);
   dt.hour=0;
   dt.min=0;
   dt.sec=0;
   return(StructToTime(dt));
  }

datetime MRVE_SessionOpenForBar(const datetime bar_time,
                                const int session_hour,
                                const int session_minute,
                                const int offset_sec)
  {
   const datetime adj=bar_time+(datetime)offset_sec;
   MqlDateTime dt;
   TimeToStruct(adj,dt);
   dt.hour=session_hour;
   dt.min=session_minute;
   dt.sec=0;
   datetime today_open=StructToTime(dt);
   if(adj<today_open)
      today_open-=(datetime)86400;
   return(today_open);
  }

long MRVE_VwapPeriodKey(const ENUM_MRVE_VWAP_RESET mode,
                        const datetime bar_time,
                        const int session_hour,
                        const int session_minute,
                        const int offset_sec)
  {
   if(mode==MRVE_VWAP_FX_DAILY)
      return((long)MRVE_BrokerDayStart(bar_time));
   if(mode==MRVE_VWAP_WEEKLY)
      return((long)MRVE_MondayWeekStart(bar_time));
   return((long)MRVE_SessionOpenForBar(bar_time,session_hour,session_minute,offset_sec));
  }

bool MRVE_FindVwapRange(const string sym,
                        const ENUM_TIMEFRAMES tf,
                        const int sig_shift,
                        const ENUM_MRVE_VWAP_RESET mode,
                        const int session_hour,
                        const int session_minute,
                        const int offset_sec,
                        int &out_start_shift,
                        int &out_end_shift)
  {
   out_end_shift=sig_shift;
   const datetime t_sig=iTime(sym,tf,sig_shift);
   if(t_sig==0)
      return(false);
   const long key_sig=MRVE_VwapPeriodKey(mode,t_sig,session_hour,session_minute,offset_sec);
   int oldest=sig_shift;
   const int bars_total=iBars(sym,tf);
   for(int sh=sig_shift+1; sh<bars_total; sh++)
     {
      const datetime t=iTime(sym,tf,sh);
      if(t==0)
         break;
      const long k=MRVE_VwapPeriodKey(mode,t,session_hour,session_minute,offset_sec);
      if(k!=key_sig)
         break;
      oldest=sh;
     }
   out_start_shift=oldest;
   return(true);
  }

bool MRVE_ComputeVWAPAtShift(const string sym,
                             const ENUM_TIMEFRAMES tf,
                             const int sig_shift,
                             const ENUM_MRVE_VWAP_RESET mode,
                             const int session_hour,
                             const int session_minute,
                             const int offset_sec,
                             double &out_vwap)
  {
   out_vwap=0.0;
   int s0,e0;
   if(!MRVE_FindVwapRange(sym,tf,sig_shift,mode,session_hour,session_minute,offset_sec,s0,e0))
      return(false);
   double sum_pv=0.0;
   double sum_v=0.0;
   for(int sh=s0; sh>=e0; sh--)
     {
      MqlRates r[];
      if(CopyRates(sym,tf,sh,1,r)!=1)
         continue;
      const double tp=MRVE_TypicalPrice(r[0].high,r[0].low,r[0].close);
      const long vol=(long)iVolume(sym,tf,sh);
      if(vol<=0)
         continue;
      sum_pv+=tp*(double)vol;
      sum_v+=(double)vol;
     }
   if(sum_v<=0.0)
      return(false);
   out_vwap=sum_pv/sum_v;
   return(true);
  }

#endif // MRVE_UTILS_VWAPCALC_MQH
