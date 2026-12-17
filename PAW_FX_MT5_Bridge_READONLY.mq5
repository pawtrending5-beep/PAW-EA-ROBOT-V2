//+------------------------------------------------------------------+
//| PAW FX GOLD PRO V2 - MT5 Bridge (READ ONLY)                      |
//| Sends market/account telemetry to the PAW FX bridge API.         |
//| This EA DOES NOT open, modify, or close trades.                  |
//+------------------------------------------------------------------+
#property strict
#property version "2.00"
#property description "Read-only telemetry connector for PAW FX GOLD Android."

input string BridgeBaseURL = "https://YOUR-BRIDGE-DOMAIN";
input string BridgeToken = "REPLACE_WITH_LONG_RANDOM_TOKEN";
input int HeartbeatSeconds = 5;

string JsonEscape(string value)
{
   StringReplace(value, "\\", "\\\\");
   StringReplace(value, "\"", "\\\"");
   StringReplace(value, "\r", "");
   StringReplace(value, "\n", " ");
   return value;
}

int OnInit()
{
   if(StringFind(BridgeBaseURL, "https://") != 0)
   {
      Print("PAW FX Bridge: HTTPS URL required. Configure a secure HTTPS tunnel.");
      return INIT_PARAMETERS_INCORRECT;
   }
   if(StringLen(BridgeToken) < 32 || StringFind(BridgeToken, "REPLACE_") == 0)
   {
      Print("PAW FX Bridge: Set a long random BridgeToken in EA inputs.");
      return INIT_PARAMETERS_INCORRECT;
   }
   EventSetTimer(MathMax(HeartbeatSeconds, 5));
   SendHeartbeat();
   Print("PAW FX Bridge READ-ONLY initialized. No trading functions are present.");
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   EventKillTimer();
}

void OnTimer()
{
   SendHeartbeat();
}

void SendHeartbeat()
{
   bool terminalConnected=(bool)TerminalInfoInteger(TERMINAL_CONNECTED);
   MqlTick tick;
   bool hasTick=SymbolInfoTick(_Symbol,tick);
   double bid=hasTick ? tick.bid : 0.0;
   double ask=hasTick ? tick.ask : 0.0;
   double balance=AccountInfoDouble(ACCOUNT_BALANCE);
   double equity=AccountInfoDouble(ACCOUNT_EQUITY);
   double margin=AccountInfoDouble(ACCOUNT_MARGIN);
   double freeMargin=AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   int positions=PositionsTotal();
   string currency=AccountInfoString(ACCOUNT_CURRENCY);
   string server=AccountInfoString(ACCOUNT_SERVER);

   string json=StringFormat(
      "{\"terminal_connected\":%s,\"symbol\":\"%s\",\"timeframe\":\"%s\",\"bid\":%.10f,\"ask\":%.10f,\"spread_points\":%d,\"balance\":%.2f,\"equity\":%.2f,\"margin\":%.2f,\"free_margin\":%.2f,\"currency\":\"%s\",\"server\":\"%s\",\"open_positions\":%d,\"trade_allowed\":%s}",
      terminalConnected ? "true" : "false",
      JsonEscape(_Symbol),
      EnumToString((ENUM_TIMEFRAMES)_Period),
      bid,ask,(int)SymbolInfoInteger(_Symbol,SYMBOL_SPREAD),
      balance,equity,margin,freeMargin,
      JsonEscape(currency),JsonEscape(server),positions,
      (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED)) ? "true" : "false"
   );

   char data[];
   int copied=StringToCharArray(json,data,0,WHOLE_ARRAY,CP_UTF8);
   if(copied>0) ArrayResize(data,copied-1);
   char result[];
   string responseHeaders;
   string headers="Content-Type: application/json\r\nAuthorization: Bearer "+BridgeToken+"\r\n";
   string url=BridgeBaseURL+"/api/mt5/heartbeat";
   ResetLastError();
   int code=WebRequest("POST",url,headers,5000,data,result,responseHeaders);
   if(code==200)
      Print("PAW FX Bridge heartbeat OK. ",_Symbol," bid=",DoubleToString(bid,_Digits));
   else
      Print("PAW FX Bridge request failed. HTTP=",code," error=",GetLastError(),
            ". Check WebRequest allowlist, URL, HTTPS tunnel and token.");
}
//+------------------------------------------------------------------+
