# My Gold Robot – Opening Range Breakout EA for MT5

An open-source **MetaTrader 5 Expert Advisor (MQL5)** that trades the **opening range breakout** on Gold (XAUUSD) with strict risk controls, built for **small accounts** (fixed 0.01 lot + risk guard).

> **Disclaimer:** Educational project. Not financial advice. Trading leveraged products carries a high risk of loss. Past or backtested performance does not guarantee future results. Always test on a demo account first.

---

## How it works

```mermaid
flowchart TD
    A[Build range: high/low in session window] --> B{Range size valid?}
    B -- No --> Z[No trades today]
    B -- Yes --> C[Wait for M5 candle CLOSE beyond range + buffer]
    C --> D{Filters pass? EMA trend / ADX / ATR / spread / news}
    D -- No --> C
    D -- Yes --> E{Risk guard: loss at SL <= max % of balance?}
    E -- No --> C
    E -- Yes --> F[Open trade: SL at range midpoint, TP at 1:2 R:R]
    F --> G[Break-even at 1R, optional ATR trail]
    G --> H[Close all at end-of-day time]
```

1. **Range:** records the high and low of a configurable time window (broker server time).
2. **Breakout:** enters only on a candle **close** beyond the range plus a buffer (optionally waits for a retest).
3. **Filters:** EMA trend direction, optional ADX strength, ATR volatility, max spread, high-impact USD news avoidance.
4. **Risk:** fixed lot (default 0.01) or % risk; a **guard skips any trade** whose stop-loss loss would exceed a set % of balance; **daily loss limit** pauses trading.
5. **Exit:** take profit at a fixed R:R (default 1:2), break-even after 1R, optional ATR trailing stop, forced close at end of day.

## Features
- Fixed-lot and %-risk position sizing
- Per-trade risk guard and daily loss limit
- Trend (EMA), ADX and ATR filters
- Retest entry option
- Break-even and ATR trailing stop
- News filter via MT5 economic calendar
- On-chart dashboard and range box
- Optional account-number lock

## Installation
1. In MT5: **File → Open Data Folder → MQL5 → Experts**.
2. Copy `MQL5/Experts/MyGoldRobot_v2.mq5` there.
3. Open **MetaEditor (F4)**, open the file, press **F7** to compile (expect 0 errors).
4. In MT5 Navigator: right-click **Expert Advisors → Refresh**.
5. Open a **XAUUSD** chart on **M5**, drag the EA onto it, tick **Allow Algo Trading**, set inputs, press **OK**.
6. Enable the **Algo Trading** toolbar button.

## Inputs
See [docs/INPUTS.md](docs/INPUTS.md) for every input, defaults and recommended values.

**Important – symbol digits:** many brokers quote Gold with 3 digits (e.g. `3786.386`, 1 point = 0.001). The defaults assume 2 digits (1 point = 0.01). For 3-digit symbols multiply all point-based inputs by 10 (table in the inputs doc).

## Testing
- Strategy Tester → model **Every tick based on real ticks**, symbol XAUUSD, M5.
- Record your settings, period and results for every test.
- Validate with an out-of-sample period and a forward test on demo/cent before any live use.

## Results
Verified results will be published here after backtest + forward testing.

| Metric | Value |
|---|---|
| Test period | _TBD_ |
| Trades | _TBD_ |
| Profit factor | _TBD_ |
| Max drawdown | _TBD_ |
| Win rate / Avg R | _TBD_ |
| Forward test link (Myfxbook/FXBlue) | _TBD_ |

## Roadmap
- [ ] Price-based (dollar) inputs that work on any digit format
- [ ] CSV trade log
- [ ] Session presets (London / New York / Asia)
- [ ] Performance panel (win rate, avg R, profit factor)
- [ ] Multi-symbol support

## License
MIT – see [LICENSE](LICENSE).
