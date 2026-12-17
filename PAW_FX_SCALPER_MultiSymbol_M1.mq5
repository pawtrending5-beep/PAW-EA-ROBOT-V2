//+------------------------------------------------------------------+
//| PAW FX SCALPER - Multi-Symbol M1 Expert Advisor                  |
//| Symbols: XAUUSDm, BTCUSDm, EURUSDm                                |
//| EMA 9/21 + RSI 14 + MACD 12/26/9 + ATR 14                        |
//| Auto execution; risk capped at 1% per trade; DEMO lock default.  |
//+------------------------------------------------------------------+
#property strict
#property version   "1.20"
#property description "PAW FX multi-symbol M1 scalper. DEMO-only by default. Test first."

#include <Trade/Trade.mqh>
CTrade trade;

input string          InpSymbols              = "XAUUSDm,BTCUSDm,EURUSDm";
input ENUM_TIMEFRAMES InpTimeframe            = PERIOD_M1;
input bool            InpEnableAutoTrading    = true;
input bool            InpDemoAccountOnly      = true;
input double          InpRiskPercent          = 1.0;     // Hard cap: 1% of equity per trade
input double          InpRewardRisk           = 1.5;
input int             InpFastEMA              = 9;
input int             InpSlowEMA              = 21;
input int             InpRSIPeriod             = 14;
input int             InpMACDFast              = 12;
input int             InpMACDSlow              = 26;
input int             InpMACDSignal            = 9;
input int             InpATRPeriod              = 14;
input double          InpATRStopMultiplier    = 1.5;
input int             InpMaxSpreadPoints       = 0;      // 0 = disabled; points are broker-specific
input int             InpMaxSlippagePoints     = 30;
input ulong           InpMagicNumber           = 9122612;
input int             InpScanIntervalSeconds   = 2;
input bool            InpOnePositionPerSymbol  = true;

struct SymbolState
{
   string name;
   int emaFast, emaSlow, rsi, macd, atr;
   datetime lastBarTime;
   bool ready;
};
SymbolState states[];
string configuredSymbols[];
CTrade executor;

//+------------------------------------------------------------------+
int OnInit()
{
   if(InpTimeframe != PERIOD_M1)
   {
      Print("PAW FX SCALPER: This build is configured for M1 only.");
      return INIT_PARAMETERS_INCORRECT;
   }
   if(InpRiskPercent <= 0.0 || InpRewardRisk <= 0.0 ||
      InpFastEMA <= 0 || InpSlowEMA <= InpFastEMA ||
      InpRSIPeriod <= 0 || InpATRPeriod <= 0 || InpATRStopMultiplier <= 0)
   {
      Print("PAW FX SCALPER: Invalid strategy/risk inputs.");
      return INIT_PARAMETERS_INCORRECT;
   }
   if(InpRiskPercent > 1.0)
      Print("PAW FX SCALPER: Risk input is capped internally at 1.0%.");

   executor.SetExpertMagicNumber(InpMagicNumber);
   executor.SetDeviationInPoints(InpMaxSlippagePoints);

   int count = StringSplit(InpSymbols, ',', configuredSymbols);
   if(count <= 0) return INIT_FAILED;
   ArrayResize(states, count);

   int active = 0;
   for(int i=0; i<count; i++)
   {
      StringTrimLeft(configuredSymbols[i]);
      StringTrimRight(configuredSymbols[i]);
      states[i].name = configuredSymbols[i];
      states[i].ready = false;
      states[i].lastBarTime = 0;
      states[i].emaFast = INVALID_HANDLE;
      states[i].emaSlow = INVALID_HANDLE;
      states[i].rsi = INVALID_HANDLE;
      states[i].macd = INVALID_HANDLE;
      states[i].atr = INVALID_HANDLE;

      if(states[i].name == "") continue;
      if(!SymbolSelect(states[i].name, true))
      {
         Print("PAW FX SCALPER: Symbol not found: ", states[i].name,
               ". Check exact broker symbol and suffix.");
         continue;
      }

      string s = states[i].name;
      states[i].emaFast = iMA(s, PERIOD_M1, InpFastEMA, 0, MODE_EMA, PRICE_CLOSE);
      states[i].emaSlow = iMA(s, PERIOD_M1, InpSlowEMA, 0, MODE_EMA, PRICE_CLOSE);
      states[i].rsi = iRSI(s, PERIOD_M1, InpRSIPeriod, PRICE_CLOSE);
      states[i].macd = iMACD(s, PERIOD_M1, InpMACDFast, InpMACDSlow,
                             InpMACDSignal, PRICE_CLOSE);
      states[i].atr = iATR(s, PERIOD_M1, InpATRPeriod);

      if(states[i].emaFast == INVALID_HANDLE || states[i].emaSlow == INVALID_HANDLE ||
         states[i].rsi == INVALID_HANDLE || states[i].macd == INVALID_HANDLE ||
         states[i].atr == INVALID_HANDLE)
      {
         Print("PAW FX SCALPER: Indicator initialization failed for ", s);
         ReleaseSymbol(i);
         continue;
      }
      states[i].ready = true;
      active++;
      Print("PAW FX SCALPER ready: ", s, " M1");
   }

   if(active == 0)
   {
      Print("PAW FX SCALPER: No configured symbols available. Check broker symbol names.");
      return INIT_FAILED;
   }

   EventSetTimer(MathMax(1, InpScanIntervalSeconds));
   Print("PAW FX SCALPER started. Symbols active=", active,
         ", Auto=", InpEnableAutoTrading,
         ", DemoOnly=", InpDemoAccountOnly,
         ", Risk cap=", DoubleToString(MathMin(InpRiskPercent,1.0),2), "% per trade.");
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void ReleaseSymbol(const int i)
{
   if(i < 0 || i >= ArraySize(states)) return;
   if(states[i].emaFast != INVALID_HANDLE) IndicatorRelease(states[i].emaFast);
   if(states[i].emaSlow != INVALID_HANDLE) IndicatorRelease(states[i].emaSlow);
   if(states[i].rsi != INVALID_HANDLE) IndicatorRelease(states[i].rsi);
   if(states[i].macd != INVALID_HANDLE) IndicatorRelease(states[i].macd);
   if(states[i].atr != INVALID_HANDLE) IndicatorRelease(states[i].atr);
   states[i].emaFast = INVALID_HANDLE;
   states[i].emaSlow = INVALID_HANDLE;
   states[i].rsi = INVALID_HANDLE;
   states[i].macd = INVALID_HANDLE;
   states[i].atr = INVALID_HANDLE;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   EventKillTimer();
   for(int i=0; i<ArraySize(states); i++) ReleaseSymbol(i);
}

//+------------------------------------------------------------------+
void OnTimer()
{
   if(!InpEnableAutoTrading) return;
   if(!TerminalInfoInteger(TERMINAL_CONNECTED) ||
      !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) ||
      !MQLInfoInteger(MQL_TRADE_ALLOWED))
      return;

   ENUM_ACCOUNT_TRADE_MODE accountMode =
      (ENUM_ACCOUNT_TRADE_MODE)AccountInfoInteger(ACCOUNT_TRADE_MODE);
   if(InpDemoAccountOnly && accountMode != ACCOUNT_TRADE_MODE_DEMO)
      return;

   for(int i=0; i<ArraySize(states); i++)
      if(states[i].ready) ScanSymbol(i);
}

//+------------------------------------------------------------------+
bool HasOpenPositionForSymbol(const string symbol)
{
   for(int p=PositionsTotal()-1; p>=0; p--)
   {
      ulong ticket = PositionGetTicket(p);
      if(ticket == 0) continue;
      // Avoid mixing this EA with a manual/other-EA position on the same symbol.
      if(PositionGetString(POSITION_SYMBOL) == symbol) return true;
   }
   return false;
}

//+------------------------------------------------------------------+
bool ReadBuffer3(const int handle, const int buffer, double &values[])
{
   ArraySetAsSeries(values, true);
   return (CopyBuffer(handle, buffer, 0, 3, values) == 3);
}

//+------------------------------------------------------------------+
void ScanSymbol(const int i)
{
   string symbol = states[i].name;
   MqlRates candles[];
   ArraySetAsSeries(candles, true);
   if(CopyRates(symbol, PERIOD_M1, 0, 3, candles) < 3) return;

   // Evaluate once at the start of each new M1 candle; indicators use closed candle [1].
   if(candles[0].time == states[i].lastBarTime) return;
   states[i].lastBarTime = candles[0].time;

   if(InpOnePositionPerSymbol && HasOpenPositionForSymbol(symbol)) return;

   MqlTick tick;
   if(!SymbolInfoTick(symbol, tick) || tick.ask <= 0 || tick.bid <= 0) return;

   double point = SymbolInfoDouble(symbol, SYMBOL_POINT);
   if(point <= 0) return;
   if(InpMaxSpreadPoints > 0)
   {
      double spread = (tick.ask - tick.bid) / point;
      if(spread > InpMaxSpreadPoints) return;
   }

   double fast[], slow[], rsi[], macdMain[], macdSignal[], atr[];
   if(!ReadBuffer3(states[i].emaFast,0,fast) ||
      !ReadBuffer3(states[i].emaSlow,0,slow) ||
      !ReadBuffer3(states[i].rsi,0,rsi) ||
      !ReadBuffer3(states[i].macd,0,macdMain) ||
      !ReadBuffer3(states[i].macd,1,macdSignal) ||
      !ReadBuffer3(states[i].atr,0,atr))
      return;

   bool buySignal = (fast[1] > slow[1] && rsi[1] > 50.0 && rsi[1] < 70.0 &&
                     macdMain[1] > macdSignal[1]);
   bool sellSignal = (fast[1] < slow[1] && rsi[1] < 50.0 && rsi[1] > 30.0 &&
                      macdMain[1] < macdSignal[1]);
   if(!buySignal && !sellSignal) return;
   if(atr[1] <= 0) return;

   long stopsLevel = SymbolInfoInteger(symbol, SYMBOL_TRADE_STOPS_LEVEL);
   double minStop = (double)stopsLevel * point;
   double stopDistance = MathMax(atr[1] * InpATRStopMultiplier, minStop + 2.0*point);

   if(buySignal) SendEntry(symbol, ORDER_TYPE_BUY, tick, stopDistance);
   else if(sellSignal) SendEntry(symbol, ORDER_TYPE_SELL, tick, stopDistance);
}

//+------------------------------------------------------------------+
int VolumeDigits(const double step)
{
   for(int d=0; d<=8; d++)
      if(MathAbs(step-NormalizeDouble(step,d)) < 1e-8) return d;
   return 8;
}

//+------------------------------------------------------------------+
double VolumeRoundDown(const string symbol, const double raw)
{
   double minVol = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
   double maxVol = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX);
   double step = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);
   if(step <= 0 || minVol <= 0) return 0.0;

   double vol = MathFloor(raw/step + 1e-10)*step;
   if(vol > maxVol) vol = MathFloor(maxVol/step)*step;
   vol = NormalizeDouble(vol, VolumeDigits(step));
   if(vol < minVol) return 0.0;
   return vol;
}

//+------------------------------------------------------------------+
double CalculateVolume(const string symbol, const ENUM_ORDER_TYPE side,
                       const double entry, const double stopLoss)
{
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   double riskMoney = equity * MathMin(InpRiskPercent,1.0) / 100.0;
   if(equity <= 0 || riskMoney <= 0) return 0.0;

   double oneLotResult = 0.0;
   if(!OrderCalcProfit(side, symbol, 1.0, entry, stopLoss, oneLotResult))
   {
      Print("PAW FX SCALPER: OrderCalcProfit failed for ",symbol,
            ". Error=",GetLastError());
      return 0.0;
   }
   double lossOneLot = MathAbs(oneLotResult);
   if(lossOneLot <= 0) return 0.0;

   double volume = VolumeRoundDown(symbol, riskMoney/lossOneLot);
   if(volume <= 0)
   {
      Print("PAW FX SCALPER: ",symbol,
            " skipped: minimum lot would exceed 1% risk budget.");
      return 0.0;
   }

   // Recheck rounded volume; if over budget, reduce by one broker volume step.
   double estimated = 0.0;
   if(!OrderCalcProfit(side,symbol,volume,entry,stopLoss,estimated)) return 0.0;
   if(MathAbs(estimated) > riskMoney*1.000001)
   {
      double step = SymbolInfoDouble(symbol,SYMBOL_VOLUME_STEP);
      volume = VolumeRoundDown(symbol,volume-step);
   }
   return volume;
}

//+------------------------------------------------------------------+
void SendEntry(const string symbol, const ENUM_ORDER_TYPE side,
               const MqlTick &tick, const double stopDistance)
{
   int digits = (int)SymbolInfoInteger(symbol,SYMBOL_DIGITS);
   double entry = (side == ORDER_TYPE_BUY ? tick.ask : tick.bid);
   double sl = (side == ORDER_TYPE_BUY ? entry-stopDistance : entry+stopDistance);
   double tp = (side == ORDER_TYPE_BUY ?
                entry+stopDistance*MathMax(InpRewardRisk,0.1) :
                entry-stopDistance*MathMax(InpRewardRisk,0.1));
   sl = NormalizeDouble(sl,digits);
   tp = NormalizeDouble(tp,digits);

   double volume = CalculateVolume(symbol,side,entry,sl);
   if(volume <= 0) return;

   executor.SetTypeFillingBySymbol(symbol);
   bool sent = false;
   if(side == ORDER_TYPE_BUY)
      sent = executor.Buy(volume,symbol,0.0,sl,tp,"PAW FX SCALPER M1 BUY");
   else
      sent = executor.Sell(volume,symbol,0.0,sl,tp,"PAW FX SCALPER M1 SELL");

   uint code = executor.ResultRetcode();
   if(!sent || (code != TRADE_RETCODE_DONE &&
                code != TRADE_RETCODE_PLACED &&
                code != TRADE_RETCODE_DONE_PARTIAL))
   {
      Print("PAW FX SCALPER: order rejected ",symbol,
            " retcode=",code," ",executor.ResultRetcodeDescription());
      return;
   }

   Print("PAW FX SCALPER: ",(side==ORDER_TYPE_BUY ? "BUY " : "SELL "),
         symbol," lots=",DoubleToString(volume,3),
         " SL=",DoubleToString(sl,digits),
         " TP=",DoubleToString(tp,digits),
         ". Requested risk cap <= 1% equity; check actual fill/costs.");
}

//+------------------------------------------------------------------+
void OnTick()
{
   // Multi-symbol scanning is timer-driven; attach EA to one chart only.
}
//+------------------------------------------------------------------+
