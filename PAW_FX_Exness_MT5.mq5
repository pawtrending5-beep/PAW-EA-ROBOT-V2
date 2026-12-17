//+------------------------------------------------------------------+
//| PAW FX GOLD - Exness MetaTrader 5 Expert Advisor                 |
//| XAUUSD M5 automatic BUY/SELL - demo locked by default            |
//| Test and validate in Strategy Tester and DEMO before any live use|
//+------------------------------------------------------------------+
#property strict
#property version   "1.10"
#property description "PAW FX GOLD: XAUUSD M5 EMA 9/21 + RSI + MACD, ATR SL, RR 1:2."

#include <Trade/Trade.mqh>
CTrade trade;

// Trading mode and safety
input bool   EnableAutoTrading = true;  // AUTO BUY & SELL
input bool   DemoAccountOnly   = true;  // Safety lock: DEMO accounts only
input double RiskPercent       = 1.0;   // Risk target: 1% of balance
input double RewardRiskRatio   = 2.0;   // Take profit = 2 x stop distance
input int    MaxPositions      = 1;     // Maximum open positions for this symbol

// Strategy
input int    FastEMA           = 9;
input int    SlowEMA           = 21;
input int    RSIPeriod         = 14;
input double RSI_Buy_Min       = 52.0;
input double RSI_Sell_Max      = 48.0;
input int    MACD_Fast         = 12;
input int    MACD_Slow         = 26;
input int    MACD_Signal       = 9;
input int    ATRPeriod         = 14;
input double ATR_Stop_Multiplier = 2.0;

// Execution controls
input int    MaxSpreadPoints   = 50;
input ulong  MagicNumber       = 9122609;
input int    DeviationPoints   = 20;

int hFast=INVALID_HANDLE, hSlow=INVALID_HANDLE;
int hRSI=INVALID_HANDLE, hMACD=INVALID_HANDLE, hATR=INVALID_HANDLE;
datetime lastBar=0;

bool IsGoldSymbol()
{
   string symbol=_Symbol;
   StringToUpper(symbol);
   return (StringFind(symbol,"XAUUSD")==0);
}

int OnInit()
{
   if(!IsGoldSymbol())
   {
      Print("PAW FX GOLD: Attach to XAUUSD (suffixes such as XAUUSDm are supported).");
      return INIT_FAILED;
   }
   if(_Period!=PERIOD_M5)
   {
      Print("PAW FX GOLD: Please attach the EA to the M5 timeframe.");
      return INIT_FAILED;
   }
   if(FastEMA<=0 || SlowEMA<=FastEMA || RSIPeriod<=0 ||
      RiskPercent<=0 || RiskPercent>1.0 || RewardRiskRatio<=0 ||
      ATRPeriod<=0 || ATR_Stop_Multiplier<=0 || MaxPositions<1)
   {
      Print("PAW FX GOLD: Invalid inputs. RiskPercent must be > 0 and <= 1.");
      return INIT_PARAMETERS_INCORRECT;
   }

   hFast=iMA(_Symbol,PERIOD_M5,FastEMA,0,MODE_EMA,PRICE_CLOSE);
   hSlow=iMA(_Symbol,PERIOD_M5,SlowEMA,0,MODE_EMA,PRICE_CLOSE);
   hRSI=iRSI(_Symbol,PERIOD_M5,RSIPeriod,PRICE_CLOSE);
   hMACD=iMACD(_Symbol,PERIOD_M5,MACD_Fast,MACD_Slow,MACD_Signal,PRICE_CLOSE);
   hATR=iATR(_Symbol,PERIOD_M5,ATRPeriod);

   if(hFast==INVALID_HANDLE || hSlow==INVALID_HANDLE ||
      hRSI==INVALID_HANDLE || hMACD==INVALID_HANDLE || hATR==INVALID_HANDLE)
   {
      Print("PAW FX GOLD: Failed to create indicator handles.");
      return INIT_FAILED;
   }

   trade.SetExpertMagicNumber(MagicNumber);
   trade.SetDeviationInPoints(DeviationPoints);
   trade.SetTypeFillingBySymbol(_Symbol);
   Print("PAW FX GOLD initialized on ",_Symbol," M5. Auto=",EnableAutoTrading,
         ", DemoOnly=",DemoAccountOnly,", Risk=",RiskPercent,"%");
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   if(hFast!=INVALID_HANDLE) IndicatorRelease(hFast);
   if(hSlow!=INVALID_HANDLE) IndicatorRelease(hSlow);
   if(hRSI!=INVALID_HANDLE) IndicatorRelease(hRSI);
   if(hMACD!=INVALID_HANDLE) IndicatorRelease(hMACD);
   if(hATR!=INVALID_HANDLE) IndicatorRelease(hATR);
}

bool ReadValue(const int handle,const int buffer,const int shift,double &value)
{
   double data[];
   ArraySetAsSeries(data,true);
   if(CopyBuffer(handle,buffer,shift,1,data)!=1) return false;
   value=data[0];
   return true;
}

int VolumeDigits(const double step)
{
   for(int digits=0;digits<=8;digits++)
      if(MathAbs(step-NormalizeDouble(step,digits))<1e-8) return digits;
   return 8;
}

double NormalizeVolumeDown(double volume)
{
   double vmin=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
   double vmax=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MAX);
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   if(step<=0 || vmin<=0 || volume<vmin) return 0;

   volume=MathMin(volume,vmax);
   volume=MathFloor((volume+1e-10)/step)*step;
   volume=NormalizeDouble(volume,VolumeDigits(step));
   if(volume<vmin) return 0;
   return volume;
}

double CalculateVolume(const double stopDistance)
{
   double balance=AccountInfoDouble(ACCOUNT_BALANCE);
   double riskMoney=balance*RiskPercent/100.0;
   double tickSize=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
   double tickValue=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tickValue<=0) tickValue=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_VALUE);
   if(tickSize<=0 || tickValue<=0 || stopDistance<=0 || riskMoney<=0) return 0;

   double lossPerLot=(stopDistance/tickSize)*tickValue;
   if(lossPerLot<=0) return 0;

   // Round DOWN to broker volume step; never force minimum lot above risk budget.
   double rawVolume=riskMoney/lossPerLot;
   return NormalizeVolumeDown(rawVolume);
}

int CountSymbolPositions()
{
   int count=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
   {
      ulong ticket=PositionGetTicket(i);
      if(ticket>0 && PositionGetString(POSITION_SYMBOL)==_Symbol)
         count++;
   }
   return count;
}

void OnTick()
{
   datetime barTime=iTime(_Symbol,PERIOD_M5,0);
   if(barTime==0 || barTime==lastBar) return;
   lastBar=barTime; // Evaluate signals once per newly opened M5 candle.

   if(!EnableAutoTrading) return;
   if(!TerminalInfoInteger(TERMINAL_CONNECTED) ||
      !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
      !MQLInfoInteger(MQL_TRADE_ALLOWED)) return;

   ENUM_ACCOUNT_TRADE_MODE accountMode=
      (ENUM_ACCOUNT_TRADE_MODE)AccountInfoInteger(ACCOUNT_TRADE_MODE);
   if(DemoAccountOnly && accountMode!=ACCOUNT_TRADE_MODE_DEMO)
   {
      Print("PAW FX GOLD SAFETY LOCK: DEMO account required. No order sent.");
      return;
   }

   long spread=SymbolInfoInteger(_Symbol,SYMBOL_SPREAD);
   if(spread<0 || spread>MaxSpreadPoints) return;
   if(CountSymbolPositions()>=MaxPositions) return;

   double fast1,fast2,slow1,slow2,rsi,macdMain,macdSignal,atr;
   if(!ReadValue(hFast,0,1,fast1) || !ReadValue(hFast,0,2,fast2) ||
      !ReadValue(hSlow,0,1,slow1) || !ReadValue(hSlow,0,2,slow2) ||
      !ReadValue(hRSI,0,1,rsi) || !ReadValue(hMACD,0,1,macdMain) ||
      !ReadValue(hMACD,1,1,macdSignal) || !ReadValue(hATR,0,1,atr)) return;
   if(atr<=0) return;

   // Closed-candle EMA crossover with RSI and MACD confirmation.
   bool buy=(fast2<=slow2 && fast1>slow1 &&
             rsi>=RSI_Buy_Min && macdMain>macdSignal);
   bool sell=(fast2>=slow2 && fast1<slow1 &&
              rsi<=RSI_Sell_Max && macdMain<macdSignal);
   if(!buy && !sell) return;

   double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
   double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   if(ask<=0 || bid<=0 || ask<=bid) return;

   double point=SymbolInfoDouble(_Symbol,SYMBOL_POINT);
   int digits=(int)SymbolInfoInteger(_Symbol,SYMBOL_DIGITS);
   long stopsLevel=SymbolInfoInteger(_Symbol,SYMBOL_TRADE_STOPS_LEVEL);
   double minStopDistance=(double)stopsLevel*point;
   double stopDistance=MathMax(atr*ATR_Stop_Multiplier,minStopDistance+2.0*point);
   double volume=CalculateVolume(stopDistance);

   if(volume<=0)
   {
      Print("PAW FX GOLD: Trade skipped. Broker minimum lot would exceed the 1% risk budget.");
      return;
   }

   double sl=0,tp=0;
   bool sent=false;
   if(buy)
   {
      sl=NormalizeDouble(ask-stopDistance,digits);
      tp=NormalizeDouble(ask+stopDistance*RewardRiskRatio,digits);
      sent=trade.Buy(volume,_Symbol,0,sl,tp,"PAW FX GOLD M5 BUY");
   }
   else if(sell)
   {
      sl=NormalizeDouble(bid+stopDistance,digits);
      tp=NormalizeDouble(bid-stopDistance*RewardRiskRatio,digits);
      sent=trade.Sell(volume,_Symbol,0,sl,tp,"PAW FX GOLD M5 SELL");
   }

   uint retcode=trade.ResultRetcode();
   if(!sent || (retcode!=TRADE_RETCODE_DONE &&
                retcode!=TRADE_RETCODE_PLACED &&
                retcode!=TRADE_RETCODE_DONE_PARTIAL))
   {
      Print("PAW FX GOLD order failed: ",retcode," ",
            trade.ResultRetcodeDescription());
   }
   else
   {
      Print("PAW FX GOLD order accepted. Side=",buy ? "BUY" : "SELL",
            ", volume=",volume,", SL=",sl,", TP=",tp,
            ". Verify actual fill and risk in MT5.");
   }
}
