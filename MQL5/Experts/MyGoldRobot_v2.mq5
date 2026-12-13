//+------------------------------------------------------------------+
//|  MyGoldRobot_v2.mq5 - Opening Range Breakout EA (built for small  |
//|  accounts: fixed 0.01 lot + risk guard)                           |
//|                                                                    |
//|  Features: range breakout, optional retest entry, EMA trend       |
//|  filter, ADX filter, ATR volatility filter, session + news        |
//|  filter, break-even, ATR trailing, daily loss limit, on-chart     |
//|  dashboard, optional account lock.                                |
//+------------------------------------------------------------------+
#property copyright "My Own Robot"
#property version   "2.00"
#property strict

#include <Trade\Trade.mqh>

enum ENUM_SL_MODE  { SL_OPPOSITE_SIDE = 0, SL_MIDPOINT = 1, SL_ATR = 2 };
enum ENUM_LOT_MODE { LOT_FIXED = 0, LOT_RISK_PERCENT = 1 };

input group "=== General ==="
input ulong           InpMagic          = 20260102;        // Magic number
input ENUM_TIMEFRAMES InpTF             = PERIOD_M5;       // Entry timeframe
input long            InpAllowedAccount = 0;               // Lock to account number (0 = any)

input group "=== Range (BROKER SERVER TIME) ==="
input int             InpRangeStartH    = 9;               // Range start hour
input int             InpRangeStartM    = 0;               // Range start minute
input int             InpRangeEndH      = 10;              // Range end hour
input int             InpRangeEndM      = 0;               // Range end minute
input int             InpTradeEndH      = 20;              // Stop opening trades at hour
input int             InpCloseH         = 22;              // Close everything at hour
input double          InpMinRangePts    = 150;             // Min range size (points)
input double          InpMaxRangePts    = 1000;            // Max range size (points)
input double          InpBufferPts      = 20;              // Breakout buffer (points)

input group "=== Lot size & risk (small account safe) ==="
input ENUM_LOT_MODE   InpLotMode        = LOT_FIXED;       // Lot mode
input double          InpFixedLots      = 0.01;            // Fixed lot size
input double          InpRiskPct        = 1.5;             // Risk % (only if LOT_RISK_PERCENT)
input double          InpMaxRiskPct     = 10.0;            // GUARD: skip trade if loss > this % of balance
input double          InpRR             = 2.0;             // Reward : Risk
input ENUM_SL_MODE    InpSLMode         = SL_MIDPOINT;     // Stop loss placement
input double          InpATRSLMult      = 1.0;             // ATR multiplier (SL_ATR mode)
input int             InpMaxTrades      = 2;               // Max trades per day
input double          InpDailyLossPct   = 8.0;             // Stop trading today if loss reaches this %
input double          InpMaxSpreadPts   = 60;              // Max spread (points)

input group "=== Entry style ==="
input bool            InpUseRetest      = false;           // Wait for retest of range edge
input double          InpRetestTolPts   = 50;              // Retest tolerance (points)
input int             InpRetestMaxBars  = 24;              // Cancel retest after N bars

input group "=== Filters ==="
input bool            InpUseTrend       = true;            // EMA trend filter
input ENUM_TIMEFRAMES InpTrendTF        = PERIOD_H1;       // Trend timeframe
input int             InpEMAPeriod      = 100;             // EMA period
input bool            InpUseADX         = false;           // ADX filter
input int             InpADXPeriod      = 14;              // ADX period
input double          InpADXMin         = 20;              // Min ADX
input ENUM_TIMEFRAMES InpATRTF          = PERIOD_M15;      // ATR timeframe
input int             InpATRPeriod      = 14;              // ATR period
input double          InpMinATRPts      = 0;               // Min ATR points (0 = off)
input double          InpMaxATRPts      = 0;               // Max ATR points (0 = off)

input group "=== Position management ==="
input bool            InpUseBE          = true;            // Break-even
input double          InpBETriggerR     = 1.0;             // BE after N x R
input double          InpBEOffsetPts    = 10;              // BE offset (points)
input bool            InpUseTrail       = false;           // ATR trailing stop
input double          InpTrailStartR    = 1.5;             // Start trailing after N x R
input double          InpTrailATRMult   = 1.0;             // Trail distance = ATR x this

input group "=== News filter (live only) ==="
input bool            InpUseNews        = true;            // Avoid high-impact USD news
input int             InpNewsBeforeMin  = 30;              // Minutes before
input int             InpNewsAfterMin   = 30;              // Minutes after

input group "=== Display ==="
input bool            InpShowPanel      = true;            // Show dashboard
input bool            InpDrawRange      = true;            // Draw range box

CTrade   trade;
int      hEMA = INVALID_HANDLE, hADX = INVALID_HANDLE, hATR = INVALID_HANDLE;

datetime g_day = 0, g_lastBar = 0, g_newsCheck = 0, g_panelT = 0;
bool     g_rangeReady = false, g_rangeValid = false, g_newsBlock = false;
double   g_high = 0, g_low = 0;
int      g_trades = 0;
bool     g_boughtToday = false, g_soldToday = false;
bool     g_brokeUp = false, g_brokeDn = false;
int      g_upBars = 0, g_dnBars = 0;
string   g_status = "Starting";

//+------------------------------------------------------------------+
datetime TodayAt(int h, int m)
{
   MqlDateTime d;
   TimeToStruct(TimeCurrent(), d);
   d.hour = h; d.min = m; d.sec = 0;
   return StructToTime(d);
}

double Buf(int handle, int buffer, int shift)
{
   if(handle == INVALID_HANDLE) return 0;
   double b[1];
   if(CopyBuffer(handle, buffer, shift, 1, b) != 1) return 0;
   return b[0];
}

//+------------------------------------------------------------------+
int OnInit()
{
   if(InpAllowedAccount != 0 && AccountInfoInteger(ACCOUNT_LOGIN) != InpAllowedAccount)
   {
      Print("This robot is not licensed for account ", AccountInfoInteger(ACCOUNT_LOGIN));
      return INIT_FAILED;
   }
   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(30);
   trade.SetTypeFillingBySymbol(_Symbol);

   hEMA = iMA(_Symbol, InpTrendTF, InpEMAPeriod, 0, MODE_EMA, PRICE_CLOSE);
   hADX = iADX(_Symbol, InpTrendTF, InpADXPeriod);
   hATR = iATR(_Symbol, InpATRTF, InpATRPeriod);
   if(hEMA == INVALID_HANDLE || hADX == INVALID_HANDLE || hATR == INVALID_HANDLE)
   {
      Print("Indicator handle error");
      return INIT_FAILED;
   }
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   if(hEMA != INVALID_HANDLE) IndicatorRelease(hEMA);
   if(hADX != INVALID_HANDLE) IndicatorRelease(hADX);
   if(hATR != INVALID_HANDLE) IndicatorRelease(hATR);
   ObjectsDeleteAll(0, "MGR_");
   Comment("");
}

//+------------------------------------------------------------------+
void ResetDay()
{
   g_rangeReady = false; g_rangeValid = false;
   g_high = 0; g_low = 0;
   g_trades = 0;
   g_boughtToday = false; g_soldToday = false;
   g_brokeUp = false; g_brokeDn = false;
   g_upBars = 0; g_dnBars = 0;
   ObjectsDeleteAll(0, "MGR_");
}

//+------------------------------------------------------------------+
bool ComputeRange()
{
   datetime t0 = TodayAt(InpRangeStartH, InpRangeStartM);
   datetime t1 = TodayAt(InpRangeEndH, InpRangeEndM);
   MqlRates r[];
   int n = CopyRates(_Symbol, InpTF, t0, t1 - 1, r);
   if(n <= 0) return false;

   double hi = r[0].high, lo = r[0].low;
   for(int i = 1; i < n; i++)
   {
      if(r[i].high > hi) hi = r[i].high;
      if(r[i].low  < lo) lo = r[i].low;
   }
   g_high = hi; g_low = lo;
   double sizePts = (hi - lo) / _Point;
   g_rangeValid = (sizePts >= InpMinRangePts && sizePts <= InpMaxRangePts);
   PrintFormat("Range: high=%.2f low=%.2f size=%.0f pts valid=%s",
               hi, lo, sizePts, g_rangeValid ? "yes" : "no");

   if(InpDrawRange)
   {
      string nm = "MGR_BOX";
      ObjectCreate(0, nm, OBJ_RECTANGLE, 0, t0, hi, TodayAt(InpTradeEndH, 0), lo);
      ObjectSetInteger(0, nm, OBJPROP_COLOR, g_rangeValid ? clrDodgerBlue : clrGray);
      ObjectSetInteger(0, nm, OBJPROP_FILL, false);
      ObjectSetInteger(0, nm, OBJPROP_WIDTH, 1);
   }
   return true;
}

//+------------------------------------------------------------------+
bool NewsBlocked()
{
   if(!InpUseNews) return false;
   datetime now = TimeTradeServer();
   if(now - g_newsCheck < 60) return g_newsBlock;
   g_newsCheck = now;
   g_newsBlock = false;

   MqlCalendarValue v[];
   if(CalendarValueHistory(v, now - InpNewsAfterMin * 60, now + InpNewsBeforeMin * 60) <= 0)
      return false;

   for(int i = 0; i < ArraySize(v); i++)
   {
      MqlCalendarEvent ev;
      if(!CalendarEventById(v[i].event_id, ev)) continue;
      if(ev.importance != CALENDAR_IMPORTANCE_HIGH) continue;
      MqlCalendarCountry c;
      if(!CalendarCountryById(ev.country_id, c)) continue;
      if(c.currency == "USD") { g_newsBlock = true; break; }
   }
   return g_newsBlock;
}

//+------------------------------------------------------------------+
double DailyPnL()
{
   double p = 0;
   if(HistorySelect(TodayAt(0, 0), TimeCurrent()))
   {
      int n = HistoryDealsTotal();
      for(int i = 0; i < n; i++)
      {
         ulong t = HistoryDealGetTicket(i);
         if(HistoryDealGetInteger(t, DEAL_MAGIC) != (long)InpMagic) continue;
         if(HistoryDealGetString(t, DEAL_SYMBOL) != _Symbol) continue;
         if(HistoryDealGetInteger(t, DEAL_ENTRY) != DEAL_ENTRY_OUT) continue;
         p += HistoryDealGetDouble(t, DEAL_PROFIT)
            + HistoryDealGetDouble(t, DEAL_COMMISSION)
            + HistoryDealGetDouble(t, DEAL_SWAP);
      }
   }
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(!PositionSelectByTicket(tk)) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagic) continue;
      p += PositionGetDouble(POSITION_PROFIT);
   }
   return p;
}

//+------------------------------------------------------------------+
double LossPerLot(double dist)
{
   double tickVal  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickVal <= 0 || tickSize <= 0) return 0;
   return dist / tickSize * tickVal;
}

double NormalizeLots(double lots)
{
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double minL = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxL = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   lots = MathFloor(lots / step + 1e-9) * step;
   if(lots < minL) return 0;
   if(lots > maxL) lots = maxL;
   return NormalizeDouble(lots, 2);
}

//+------------------------------------------------------------------+
bool FiltersPass(bool isBuy)
{
   if(InpUseTrend)
   {
      double ema = Buf(hEMA, 0, 1);
      double cl  = iClose(_Symbol, InpTrendTF, 1);
      if(ema > 0)
      {
         if(isBuy && cl < ema)  { g_status = "Blocked: below EMA";  return false; }
         if(!isBuy && cl > ema) { g_status = "Blocked: above EMA";  return false; }
      }
   }
   if(InpUseADX)
   {
      double adx = Buf(hADX, 0, 1);
      if(adx > 0 && adx < InpADXMin) { g_status = "Blocked: ADX low"; return false; }
   }
   double atrPts = Buf(hATR, 0, 1) / _Point;
   if(InpMinATRPts > 0 && atrPts < InpMinATRPts) { g_status = "Blocked: ATR too low";  return false; }
   if(InpMaxATRPts > 0 && atrPts > InpMaxATRPts) { g_status = "Blocked: ATR too high"; return false; }
   return true;
}

//+------------------------------------------------------------------+
void OpenTrade(bool isBuy)
{
   if(!FiltersPass(isBuy)) return;

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double entry = isBuy ? ask : bid;
   double mid = (g_high + g_low) / 2.0;
   double atr = Buf(hATR, 0, 1);

   double sl;
   if(InpSLMode == SL_ATR && atr > 0)
      sl = isBuy ? entry - atr * InpATRSLMult : entry + atr * InpATRSLMult;
   else if(InpSLMode == SL_MIDPOINT)
      sl = mid;
   else
      sl = isBuy ? g_low : g_high;

   double dist = MathAbs(entry - sl);
   long stopsLvl = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   if(dist <= stopsLvl * _Point || dist <= 0) { g_status = "Skip: SL too close"; return; }

   double lossLot = LossPerLot(dist);
   if(lossLot <= 0) return;

   double lots;
   if(InpLotMode == LOT_FIXED) lots = InpFixedLots;
   else lots = AccountInfoDouble(ACCOUNT_BALANCE) * InpRiskPct / 100.0 / lossLot;
   lots = NormalizeLots(lots);
   if(lots <= 0) { g_status = "Skip: lot below minimum"; return; }

   // GUARD: never risk more than InpMaxRiskPct of balance
   double riskUSD = lots * lossLot;
   double maxUSD  = AccountInfoDouble(ACCOUNT_BALANCE) * InpMaxRiskPct / 100.0;
   if(riskUSD > maxUSD)
   {
      g_status = StringFormat("Skip: risk $%.2f > limit $%.2f", riskUSD, maxUSD);
      Print(g_status);
      return;
   }

   double tp = isBuy ? entry + dist * InpRR : entry - dist * InpRR;
   sl = NormalizeDouble(sl, _Digits);
   tp = NormalizeDouble(tp, _Digits);

   bool ok = isBuy ? trade.Buy(lots, _Symbol, 0, sl, tp, "ORBv2")
                   : trade.Sell(lots, _Symbol, 0, sl, tp, "ORBv2");
   if(ok)
   {
      g_trades++;
      if(isBuy) g_boughtToday = true; else g_soldToday = true;
      g_status = StringFormat("%s opened %.2f lot, risk $%.2f", isBuy ? "BUY" : "SELL", lots, riskUSD);
   }
   else
   {
      g_status = StringFormat("Order failed %d", trade.ResultRetcode());
      Print(g_status, " ", trade.ResultRetcodeDescription());
   }
}

//+------------------------------------------------------------------+
void ManagePositions()
{
   double atr = Buf(hATR, 0, 1);
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket)) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagic) continue;

      long   type = PositionGetInteger(POSITION_TYPE);
      double open = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl   = PositionGetDouble(POSITION_SL);
      double tp   = PositionGetDouble(POSITION_TP);
      if(tp == 0) continue;
      double riskDist = MathAbs(tp - open) / InpRR;
      double off = InpBEOffsetPts * _Point;

      if(type == POSITION_TYPE_BUY)
      {
         double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
         double profit = bid - open;
         if(InpUseBE && sl < open && profit >= riskDist * InpBETriggerR)
         {
            trade.PositionModify(ticket, NormalizeDouble(open + off, _Digits), tp);
            continue;
         }
         if(InpUseTrail && atr > 0 && profit >= riskDist * InpTrailStartR)
         {
            double nsl = NormalizeDouble(bid - atr * InpTrailATRMult, _Digits);
            if(nsl > sl + _Point * 5 && nsl > open) trade.PositionModify(ticket, nsl, tp);
         }
      }
      else if(type == POSITION_TYPE_SELL)
      {
         double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
         double profit = open - ask;
         if(InpUseBE && (sl > open || sl == 0) && profit >= riskDist * InpBETriggerR)
         {
            trade.PositionModify(ticket, NormalizeDouble(open - off, _Digits), tp);
            continue;
         }
         if(InpUseTrail && atr > 0 && profit >= riskDist * InpTrailStartR)
         {
            double nsl = NormalizeDouble(ask + atr * InpTrailATRMult, _Digits);
            if((sl == 0 || nsl < sl - _Point * 5) && nsl < open) trade.PositionModify(ticket, nsl, tp);
         }
      }
   }
}

//+------------------------------------------------------------------+
void CloseAll()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(!PositionSelectByTicket(ticket)) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagic) continue;
      trade.PositionClose(ticket);
   }
}

//+------------------------------------------------------------------+
void UpdatePanel()
{
   if(!InpShowPanel) return;
   datetime now = TimeCurrent();
   if(now == g_panelT) return;
   g_panelT = now;

   double bal = AccountInfoDouble(ACCOUNT_BALANCE);
   string s = "";
   s += "===== MY GOLD ROBOT v2 =====\n";
   s += "Symbol: " + _Symbol + "   Server time: " + TimeToString(now, TIME_MINUTES) + "\n";
   s += StringFormat("Range: %s\n", g_rangeReady ?
        StringFormat("%.2f - %.2f (%s)", g_low, g_high, g_rangeValid ? "VALID" : "INVALID") : "waiting");
   s += StringFormat("Trades today: %d / %d\n", g_trades, InpMaxTrades);
   s += StringFormat("Lot: %s %.2f   Max risk: %.1f%%\n",
        InpLotMode == LOT_FIXED ? "fixed" : "risk%", InpFixedLots, InpMaxRiskPct);
   s += StringFormat("Day P/L: $%.2f   Balance: $%.2f\n", DailyPnL(), bal);
   s += StringFormat("Spread: %.0f pts   News block: %s\n",
        (SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID)) / _Point,
        g_newsBlock ? "YES" : "no");
   s += "Status: " + g_status + "\n";
   Comment(s);
}

//+------------------------------------------------------------------+
void OnTick()
{
   datetime today = TodayAt(0, 0);
   if(today != g_day) { g_day = today; ResetDay(); }

   ManagePositions();
   UpdatePanel();

   datetime now = TimeCurrent();
   if(now >= TodayAt(InpCloseH, 0)) { CloseAll(); g_status = "Day closed"; return; }
   if(now < TodayAt(InpRangeEndH, InpRangeEndM)) { g_status = "Building range"; return; }

   if(!g_rangeReady)
   {
      if(!ComputeRange()) return;
      g_rangeReady = true;
   }
   if(!g_rangeValid) { g_status = "Range size not valid - no trades"; return; }
   if(now >= TodayAt(InpTradeEndH, 0)) { g_status = "Trading window over"; return; }
   if(g_trades >= InpMaxTrades) { g_status = "Max trades reached"; return; }

   double bal = AccountInfoDouble(ACCOUNT_BALANCE);
   if(DailyPnL() <= -bal * InpDailyLossPct / 100.0)
   { g_status = "Daily loss limit hit - stopped"; return; }

   datetime barTime = iTime(_Symbol, InpTF, 0);
   if(barTime == g_lastBar) return;
   g_lastBar = barTime;
   g_status = "Watching for breakout";

   double spreadPts = (SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID)) / _Point;
   if(spreadPts > InpMaxSpreadPts) { g_status = "Spread too high"; return; }
   if(NewsBlocked()) { g_status = "News filter active"; return; }

   double c1 = iClose(_Symbol, InpTF, 1);
   double l1 = iLow(_Symbol, InpTF, 1);
   double h1 = iHigh(_Symbol, InpTF, 1);
   double buf = InpBufferPts * _Point;
   double tol = InpRetestTolPts * _Point;

   if(!InpUseRetest)
   {
      if(!g_boughtToday && c1 > g_high + buf)      OpenTrade(true);
      else if(!g_soldToday && c1 < g_low - buf)    OpenTrade(false);
      return;
   }

   // ---- retest mode ----
   if(!g_boughtToday)
   {
      if(!g_brokeUp)
      {
         if(c1 > g_high + buf) { g_brokeUp = true; g_upBars = 0; g_status = "Up breakout, waiting retest"; }
      }
      else
      {
         g_upBars++;
         if(c1 < g_high || g_upBars > InpRetestMaxBars) g_brokeUp = false;      // failed / expired
         else if(l1 <= g_high + tol && c1 > g_high) { OpenTrade(true); g_brokeUp = false; }
      }
   }
   if(!g_soldToday)
   {
      if(!g_brokeDn)
      {
         if(c1 < g_low - buf) { g_brokeDn = true; g_dnBars = 0; g_status = "Down breakout, waiting retest"; }
      }
      else
      {
         g_dnBars++;
         if(c1 > g_low || g_dnBars > InpRetestMaxBars) g_brokeDn = false;
         else if(h1 >= g_low - tol && c1 < g_low) { OpenTrade(false); g_brokeDn = false; }
      }
   }
}
//+------------------------------------------------------------------+
