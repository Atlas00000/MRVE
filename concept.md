We are building an MT5 Expert Advisor (EA) centred around the following trading concept and system architecture:
[Mean Reversion + Volume Exhaustion
(Controlled Countertrend Reversal)
Core Behavioral Edge
Markets temporarily overshoot fair value due to:
panic,
liquidation,
emotional imbalance.
Then revert.

Best Indicator Blend
Reversion Layer
Bollinger Bands
VWAP deviation
Exhaustion Layer
RSI extremes
Stochastic extremes
Confirmation Layer
Volume climax
Reversal candle
Divergence
Volatility Context
ATR contraction after spike

Core Identity
This system fades:
emotional overextension.

Best Conditions
range-bound environments,
post-spike exhaustion,
intraday overreactions.

Weakness
strong trends,
news continuation,
momentum cascades.

]
Current Development Scope (Phase 1):
The focus right now is strictly on building the automated execution engine based on the selected indicators and signal logic. We are intentionally keeping the system lightweight and modular at this stage.
Important:
Do NOT introduce advanced filtering, AI layers, session filters, portfolio management, adaptive optimisation, or overengineered logic yet.
Do NOT add unnecessary complexity outside the core execution workflow.
The goal is simply to automate trade execution reliably using the selected indicators and trading conditions.
Core Objective:
Build a configurable execution engine capable of:
Reading indicator values and market conditions in real time
Evaluating entry conditions
Executing buy/sell trades automatically
Managing basic trade risk
Providing clean parameter configuration for optimization and future scaling
Execution Engine Requirements:
Configurable indicator inputs
Configurable entry conditions
Buy/sell execution logic
Support for market orders initially
Clean order validation before execution
Low-latency and lightweight processing
Modular architecture for future expansion
Basic Risk Management & Position Sizing:
Include foundational risk and trade management features only, such as the following:
Fixed lot size input
Optional risk-based position sizing (% (risk per trade)
Stop Loss (fixed points/pips or ATR-based if applicable)
Take Profit configuration
Risk-to-reward ratio support
Maximum spread filter
Slippage control
Maximum simultaneous open trades
Basic cooldown between trades
Magic number management
Equity/balance safety checks
Configurable trading permissions (buy only / sell only / both)
One Symbol vs Multi-Symbol
Use:
Single symbol
Single timeframe
Based strictly on the current chart
This is the correct decision for Phase 1.
Benefits:
Simpler execution flow
Easier debugging
Lower CPU usage
Cleaner state management
More reliable order tracking
Avoids synchronization complexity
Architecture assumption:
One EA instance per chart
One symbol context
One timeframe context
Avoid for now:
multi-symbol scanning
centralized portfolio engine
cross-chart communication
symbol routing
correlation logic
Future extensibility:
Your modular structure should still isolate the following:
signal engine
execution engine
risk engine
This makes future multi-symbol expansion possible without rewriting the core.
The EA should:
Be modular and extensible
Use clean separation of concerns
Support future integration of:
filters
session logic
AI optimization
volatility layers
portfolio controls
advanced trade management
multi-strategy routing
Architecture Goals:
Clean and maintainable codebase
Production-style folder structure
Clear module responsibilities
Configurable engine design
Scalable architecture without premature complexity
High execution reliability
Easy debugging and testing
Suggested Focus Areas:
Signal evaluation pipeline
Indicator management system
Trade execution module
Risk management module
Position sizing engine
Configuration/input management
Logging and debugging utilities
State and trade tracking
What I need from you:
Design the execution engine architecture
Define module responsibilities and execution workflow
Recommend an MT5 production-grade folder structure
Suggest industry best practices for EA development
Keep implementation practical, scalable, and efficient
Avoid unnecessary abstraction or feature creep
Prioritize configurability, maintainability, and execution reliability
The current objective is NOT strategy perfection or advanced intelligence.
The objective is building a strong, configurable execution foundation first.


Gap Answered
* **Formal v1 Signal Spec**

  * Primary stack:

    * Trend filter: true HTF EMA(200) — see **Higher Timeframe EMA200 (v1)**
    * Mean reversion trigger: VWAP deviation
    * Momentum exhaustion: RSI(14)
    * Participation filter: Volume Climax
  * Long logic:

    * Price below VWAP by minimum deviation threshold
    * RSI(14) < 30
    * Volume climax = true
    * Close price reclaims short EMA (e.g., EMA20) OR bullish confirmation candle — see **Confirmation Candle Rule (v1)**
    * Higher timeframe filter: last closed `TrendFilterTF` close > EMA(`TrendEMAPeriod`) on that timeframe
  * Short logic:

    * Price above VWAP deviation threshold
    * RSI(14) > 70
    * Volume climax = true
    * Close below EMA20 OR bearish confirmation candle — see **Confirmation Candle Rule (v1)**
    * Higher timeframe filter: last closed `TrendFilterTF` close < EMA(`TrendEMAPeriod`) on that timeframe
  * Boolean structure:

    * Core entry = TrendFilter AND VWAPDeviation AND RSICondition AND VolumeCondition AND ConfirmationCandle
  * Execution timing:

    * v1 should be **new-bar only**
    * Evaluate on last closed candle (`shift=1`)
    * Prevent intrabar repaint/noise
  * Entry pricing:

    * Buy at Ask
    * Sell at Bid
    * Signal derived strictly from candle close values

---

* **Higher Timeframe EMA200 (v1)**

  * Recommendation: use a **true HTF** trend filter (more robust than plotting EMA200 on the same chart as signals).
  * Example: trading timeframe = M15, trend filter = H1 EMA200.
  * Inputs:

    * `TrendFilterTF` — e.g. `PERIOD_H1`
    * `TrendEMAPeriod` — default `200`
  * Logic (last **completed** bar on `TrendFilterTF` vs EMA on that same series):

    * Long only if that bar’s **Close** > EMA(`TrendEMAPeriod`) on `TrendFilterTF`
    * Short only if that bar’s **Close** < EMA(`TrendEMAPeriod`) on `TrendFilterTF`
  * Implementation: evaluate HTF series in sync with chart signal bar (`shift=1` on chart TF); use MT5 multi-series rules so the HTF candle is the one that has **closed** relative to the signal evaluation moment.

---

* **Confirmation Candle Rule (v1)**

  * Keep deterministic and simple.
  * **Bullish confirmation**

    * Close > Open
    * Close in the **top 30%** of the candle range — i.e. `(Close - Low) / (High - Low) >= 0.70` when `High > Low`
  * **Bearish confirmation**

    * Close < Open
    * Close in the **bottom 30%** of the range — i.e. `(Close - Low) / (High - Low) <= 0.30` when `High > Low`
  * **Flat / zero-range bar** (`High == Low`): treat as **no** confirmation (condition false) unless you add a separate explicit rule later.
  * Optional enhancements (Phase 2+): engulfing pattern mode, pin bar mode, momentum candle scoring.

---

* **VWAP Definition in MT5**

  * Session-anchored VWAP
  * Reset rules:

    * FX:

      * Reset daily at broker day open
    * Indices:

      * Reset at exchange/session open — **do not rely on broker midnight** as the session anchor.
  * **VWAP session open (indices)**

    * Explicit inputs:

      * `SessionStartHour`
      * `SessionStartMinute`
      * Optional: `ServerTimeOffset` (align server time to exchange session when broker clock differs)
    * Behaviour: VWAP cumulative sums reset **exactly** at the configured session start each trading day.
    * Example: US indices — set hour/minute to the **09:30** exchange session equivalent in **server time** (adjust via `ServerTimeOffset` if needed).
  * Inputs:

    * `VWAP_Reset_Mode = Daily / Weekly / Session`
    * `VWAP_Price_Type = TypicalPrice(HLC3)`
  * Implementation:

    * Use cumulative:

      * Σ(price × volume) / Σ(volume)
  * Volume source:

    * Tick volume initially
  * Recommendation:

    * Implement now for v1
    * Anchored/custom VWAP deferred to Phase 2

---

* **“Volume Climax” Rule**

  * Use MT5 tick volume in v1
  * Real volume optional only if broker provides it
  * Recommended formula:

    * `CurrentVolume > AvgVolume(20) * Multiplier`
  * Suggested multiplier:

    * 1.8–2.5x
  * Alternative future mode:

    * Percentile-based detection (Phase 2)
  * Alignment:

    * Volume condition checked on same closed candle as RSI/VWAP signal
  * Optional filter:

    * Candle spread/body size above ATR fraction

---

* **Divergence Engine**

  * Recommendation:

    * Defer full divergence to Phase 2
  * Reason:

    * Most unstable/bug-prone component
    * Heavy optimization burden
  * If included in v1:

    * Use deterministic pivot-based divergence only
  * Algorithm:

    * Swing pivots via fractal logic

      * Pivot high:

        * High[n] > High[n±1..2]
      * Pivot low:

        * Low[n] < Low[n±1..2]
    * Bullish divergence:

      * Price lower low
      * RSI higher low
    * Bearish divergence:

      * Price higher high
      * RSI lower high
  * Limit lookback:

    * Max pivot distance = 30–50 bars
  * No “visual” divergence logic

---

* **State Model**

  * v1 recommendation:

    * One trade per symbol per direction
  * Trade tracking:

    * Magic number
    * Structured comment:

      * `MRVE_BUY`
      * `MRVE_SELL`
  * Maintain:

    * Active trade registry
    * Last trade timestamp
    * Cooldown tracker
  * Restart recovery:

    * Rebuild state from open positions on `OnInit`
  * Partial closes:

    * Optional but supported internally
  * Persisted state:

    * Only if advanced recovery becomes necessary
    * Otherwise reconstruct dynamically from terminal positions

---

* **Risk Engine Details**

  * Risk model:

    * `%RiskPerTrade`
  * Lot sizing:

    * Based on SL distance and symbol tick value
  * Must validate:

    * `SYMBOL_VOLUME_MIN`
    * `SYMBOL_VOLUME_MAX`
    * `SYMBOL_VOLUME_STEP`
  * Normalize lots to broker step
  * Pre-trade checks:

    * Margin validation
    * Free margin threshold
    * Spread filter
  * Cooldown behavior:

    * Prefer global cooldown initially
  * Max trades:

    * `MaxTotalTrades`
    * `MaxBuyTrades`
    * `MaxSellTrades`
  * Recovery/martingale:

    * Explicitly OUT of v1

---

* **ATR-Based SL/TP**

  * ATR timeframe:

    * Same timeframe as signal engine initially
  * ATR period:

    * ATR(14)
  * SL:

    * `ATR × SL_Multiplier`
  * TP:

    * `ATR × TP_Multiplier`
  * Add:

    * Minimum stop floor
    * Maximum stop cap
  * Validate against:

    * `SYMBOL_TRADE_STOPS_LEVEL`
    * Freeze level
  * Example:

    * Minimum SL = 100 points
    * Maximum SL = 3000 points

---

* **Filling and Deviation**

  * Use broker-supported:

    * `SYMBOL_TRADE_FILLING_MODE`
  * Fallback order:

    * FOK → IOC → RETURN
  * Retries:

    * 1–3 retries on requote/rejection
  * Slippage input:

    * `MaxDeviationPoints`
  * Order scope:

    * Lock v1 to:

      * Market execution only
  * Explicitly exclude:

    * Limit orders
    * Stop orders
    * Grid recovery orders

---

* **Logging / Debug**

  * Log levels:

    * ERROR
    * INFO
    * DEBUG
    * TRACE
  * Structured logging format:

    * `[MRVE][EURUSD][M15][INFO] Entry blocked: RSI filter`
  * Critical feature:

    * “Why no trade this bar”
  * Example trace:

    * TrendFilter = PASS
    * VWAPDeviation = PASS
    * RSI = FAIL
    * VolumeClimax = PASS
  * Optional:

    * CSV/file logs for optimizer analysis
  * Add:

    * AI confidence logging
    * Regime classification logging

---

* **Folder / Include Layout**

  * Recommended structure:

```text
MQL5/
├── Experts/
│   └── MRVE/
│       ├── MRVE.mq5
│       ├── MRVE.mqproj
│       ├── Config/
│       │   ├── Inputs.mqh
│       │   └── Constants.mqh
│       ├── Core/
│       │   ├── Engine.mqh
│       │   ├── StateManager.mqh
│       │   ├── TradeExecutor.mqh
│       │   └── Logger.mqh
│       ├── Signals/
│       │   ├── VWAPSignal.mqh
│       │   ├── RSIFilter.mqh
│       │   ├── VolumeClimax.mqh
│       │   ├── TrendFilter.mqh
│       │   └── Divergence.mqh
│       ├── Risk/
│       │   ├── RiskManager.mqh
│       │   ├── ATRStops.mqh
│       │   └── PositionSizing.mqh
│       ├── AI/
│       │   ├── FeatureExtractor.mqh
│       │   ├── APIClient.mqh
│       │   ├── DecisionParser.mqh
│       │   └── ConfidenceFilter.mqh
│       └── Utils/
│           ├── Indicators.mqh
│           ├── TimeUtils.mqh
│           └── MathUtils.mqh
│
├── Include/
│   └── MRVE/
│       ├── SharedTypes.mqh
│       ├── Enums.mqh
│       └── Interfaces.mqh
```

---

* **AI Layer Integration Rules**

  * EA remains deterministic execution authority
  * AI never directly places trades
  * AI returns:

    * Direction bias
    * Confidence score
    * Regime classification
    * Trade approval/rejection
  * Final execution logic:

    * `BaseSignal == TRUE AND AIConfidence >= Threshold`
  * Suggested v1 AI outputs:

    * `ALLOW_LONG`
    * `ALLOW_SHORT`
    * `NO_TRADE`
    * Confidence 0–1
  * AI timeout handling:

    * Fail-safe = no trade OR fallback deterministic-only mode
  * Feature extraction candidates:

    * VWAP distance
    * RSI slope
    * ATR regime
    * Volume spike ratio
    * Candle structure
    * Trend strength
    * Spread state
    * Time/session features
