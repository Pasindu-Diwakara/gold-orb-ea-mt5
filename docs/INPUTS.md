# Input Reference

Time inputs use **broker server time** (shown in MT5 Market Watch).
Point-based inputs depend on the symbol's digits. Defaults assume **2-digit Gold** (1 point = 0.01).
For **3-digit Gold** (e.g. Exness `XAUUSDm`, 1 point = 0.001) use the "3-digit" column.

## General
| Input | Default | Description |
|---|---|---|
| InpMagic | 20260102 | Unique ID so the EA only manages its own trades |
| InpTF | M5 | Timeframe used for range and entry candles |
| InpAllowedAccount | 0 | Lock EA to an account number (0 = any account) |

## Range
| Input | Default | Description |
|---|---|---|
| InpRangeStartH / M | 9 / 0 | Range start time |
| InpRangeEndH / M | 10 / 0 | Range end time |
| InpTradeEndH | 20 | No new trades after this hour |
| InpCloseH | 22 | All positions closed at this hour |

## Point-based inputs
| Input | 2-digit default | 3-digit value | Description |
|---|---|---|---|
| InpMinRangePts | 150 | 1500 | Minimum valid range size |
| InpMaxRangePts | 1000 | 10000 | Maximum valid range size |
| InpBufferPts | 20 | 200 | Extra distance beyond range required to trigger |
| InpMaxSpreadPts | 60 | 400 | Skip entries if spread is wider |
| InpBEOffsetPts | 10 | 100 | Break-even offset above/below entry |
| InpRetestTolPts | 50 | 500 | Retest tolerance (retest mode) |

## Lot size and risk
| Input | Default | Description |
|---|---|---|
| InpLotMode | LOT_FIXED | `LOT_FIXED` or `LOT_RISK_PERCENT` |
| InpFixedLots | 0.01 | Lot size in fixed mode |
| InpRiskPct | 1.5 | % of balance risked in percent mode |
| InpMaxRiskPct | 10 | **Guard:** skip trade if loss at SL exceeds this % of balance |
| InpRR | 2.0 | Reward:risk (take profit = SL distance x RR) |
| InpSLMode | SL_MIDPOINT | `SL_OPPOSITE_SIDE`, `SL_MIDPOINT` or `SL_ATR` |
| InpATRSLMult | 1.0 | ATR multiplier for `SL_ATR` |
| InpMaxTrades | 2 | Max trades per day (one buy, one sell) |
| InpDailyLossPct | 8 | Stop trading for the day after this % loss |

## Entry style
| Input | Default | Description |
|---|---|---|
| InpUseRetest | false | Wait for price to retest the broken range edge |
| InpRetestMaxBars | 24 | Cancel retest setup after N candles |

## Filters
| Input | Default | Description |
|---|---|---|
| InpUseTrend | true | Buy only above EMA, sell only below |
| InpTrendTF | H1 | Trend timeframe |
| InpEMAPeriod | 100 | EMA period |
| InpUseADX | false | Require minimum trend strength |
| InpADXPeriod / InpADXMin | 14 / 20 | ADX settings |
| InpATRTF / InpATRPeriod | M15 / 14 | ATR settings |
| InpMinATRPts / InpMaxATRPts | 0 / 0 | Volatility window (0 = off) |

## Position management
| Input | Default | Description |
|---|---|---|
| InpUseBE | true | Move SL to break-even |
| InpBETriggerR | 1.0 | Trigger after N x R profit |
| InpUseTrail | false | ATR trailing stop |
| InpTrailStartR | 1.5 | Start trailing after N x R |
| InpTrailATRMult | 1.0 | Trail distance = ATR x multiplier |

## News filter (live/demo only, not in Strategy Tester)
| Input | Default | Description |
|---|---|---|
| InpUseNews | true | Avoid high-impact USD news |
| InpNewsBeforeMin / AfterMin | 30 / 30 | Pause window around news |

## Display
| Input | Default | Description |
|---|---|---|
| InpShowPanel | true | On-chart dashboard |
| InpDrawRange | true | Draw the range box |

## Suggested starting set: $50 cent account, Exness XAUUSDm (3-digit)
```
InpFixedLots=0.01   InpMaxRiskPct=10   InpDailyLossPct=8   InpRR=2.0
InpMinRangePts=1500 InpMaxRangePts=10000 InpBufferPts=200
InpMaxSpreadPts=400 InpBEOffsetPts=100  InpRetestTolPts=500
InpSLMode=SL_MIDPOINT  InpUseTrend=true  InpUseRetest=false
```
