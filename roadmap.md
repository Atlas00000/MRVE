# MRVE — Phase 1 Roadmap (Execution Engine Only)

This roadmap builds the **automated execution engine** described in `concept.md` (Gap Answered): single symbol, single chart timeframe, new-bar evaluation, market orders, deterministic signals, risk, state, and logging. It is **not** a strategy-optimization roadmap and **not** a feature backlog for later phases.

**Authoritative spec:** `concept.md`  
**Out of scope for this document:** anything not required to compile, attach to one chart, and run the Phase 1 pipeline end-to-end.

---

## 1. Phase 1 goal (definition of done)

You can attach **MRVE** to **one** symbol on **one** timeframe, set inputs, and the EA will:

1. On each **new closed bar** (`shift=1`), evaluate the **v1 signal stack** (HTF EMA trend, VWAP deviation, RSI, volume climax, EMA20 reclaim **or** confirmation candle per spec).
2. If a valid long or short signal exists and **risk / spread / permissions / limits** allow it, place **one market order** with **SL/TP** per `concept.md` (ATR multipliers + floor/cap + broker stops/freeze validation).
3. Enforce **max trades**, **cooldown**, **magic + comment**, and **rebuild state from open positions on `OnInit`**.
4. Emit **structured logs** including a **“why no trade this bar”** breakdown when no order is sent.

When that behaves predictably in **Strategy Tester** and/or **demo** (your choice), Phase 1 of the **engine** is complete. Strategy profitability is explicitly **not** part of this phase.

---

## 2. Scope guardrails (avoid overengineering)

| Do in Phase 1 | Do **not** do in Phase 1 |
|----------------|---------------------------|
| Three logical areas: **Signals**, **Risk**, **Execution** (can be `.mqh` files, not “frameworks”) | Generic plugin systems, DI containers, heavy OOP hierarchies |
| `MRVE.mq5` as thin orchestrator: `OnInit` / `OnTick` / `OnDeinit` | Multi-symbol scanners, global coordinators, cross-EA communication |
| Inputs grouped in `Config/Inputs.mqh` | Auto-generated UI, external config files, databases |
| VWAP + HTF + RSI + volume + ATR + EMA per `concept.md` | Divergence engine, AI layer, session “intelligence”, portfolio logic |
| `Print` (and optional simple file log) with levels | Full observability stacks, remote logging |
| `CTrade` + symbol trade checks from `concept.md` | Pending grids, martingale, recovery modules |

**Folder layout:** Follow the **spirit** of `concept.md` (Config, Core, Signals, Risk, Utils). **Do not** add `AI/` or `Divergence.mqh` to the **build** until a later phase; omitting empty folders avoids “placeholder debt.”

---

## 3. Compile-once-before-testing (weekly rule)

**Intent:** When you sit down to **test** a week’s increment, you should not burn time fixing compile errors. Development during the week may compile often; the **weekly deliverable** is a known-good tree.

**Weekly exit gate (mandatory before Strategy Tester):**

1. **MetaEditor → Compile** (`F7`) on `MRVE.mq5` → **0 errors** (warnings acceptable only if understood and documented in a one-line comment or issue list).
2. Every `.mqh` you added that week is **reachable** from `MRVE.mq5` (no orphan includes, no half-removed symbols).
3. **No commented-out `#include`** stubs left in the main file that reference missing files.

**How weeks are structured so one build is enough before testing:**

- Each week adds **integrated** behavior behind `MRVE.mq5` (the EA always stays a complete unit).
- Prefer **feature flags** in inputs (e.g. “allow live orders”) only when strictly needed to stay safe mid-roadmap; otherwise keep behavior on and **validate with logs** instead of half-wired modules.
- End each week with a **short “Week N smoke”** in the Tester: attach, run a small date range, confirm logs — **after** the successful compile above.

---

## 4. Weekly implementation plan

Weeks assume **part-time** cadence; if you work faster, merge adjacent weeks but **keep the same order** (signals before live fire, risk before execution).

### Week 1 — Scaffolding and bar clock

**Deliverables**

- Production-style tree under `Experts/MRVE/`: `Config/`, `Core/`, `Signals/`, `Risk/`, `Utils/` (only create files you **include** this week).
- `Config/Inputs.mqh`: core inputs you know you need (magic, logging level, bar mode = new bar only, symbol is `_Symbol` / chart TF only — no multi-symbol inputs).
- `Core/Logger.mqh`: minimal levels (`ERROR`, `INFO`, `DEBUG`, `TRACE`) and a single `Log(tag, level, message)` used everywhere.
- `MRVE.mq5`: `OnInit` / `OnDeinit` / `OnTick`; **new-bar detection** (e.g. compare `iTime(_Symbol, PERIOD_CURRENT, 0)` to last stored time); on new bar log at `INFO` with chart + TF.
- Optional: `Core/Engine.mqh` with `OnNewBar()` callback invoked from `OnTick` (only if it stays trivial).

**Explicitly out of scope this week:** indicators, orders, risk math.

**Exit gate:** Compile once → run Tester → see new-bar log lines only.

---

### Week 2 — Indicators and signal evaluation (no orders)

**Deliverables**

- Handles / buffers for: **RSI(14)**, **ATR(14)**, **EMA20** on chart TF, **EMA(TrendEMAPeriod)** on `TrendFilterTF`, **tick volume** and **20-bar average volume** on chart TF.
- **VWAP** module per `concept.md`: cumulative typical price × volume / volume; **FX daily** vs **session** reset; for indices, **session start** from `SessionStartHour` / `SessionStartMinute` / optional offset — **no broker-midnight assumption** for session mode.
- **Signals:** implement pure evaluation functions (or small structs) for: HTF trend, VWAP deviation threshold, RSI threshold, volume climax multiplier, EMA20 reclaim, **confirmation candle** rule (including flat bar = false).
- On new bar: compute **long** and **short** candidate flags and a **structured pass/fail** record for logging (`TRACE` / `DEBUG`).

**Explicitly out of scope this week:** `CTrade`, lot sizing, SL/TP placement.

**Exit gate:** Compile once → Tester shows per-bar diagnostic lines; **no** orders opened.

---

### Week 3 — Risk, sizing, and intended stops (still no live orders)

**Deliverables**

- **Fixed lot** and **% risk** paths; normalize to `SYMBOL_VOLUME_MIN/MAX/STEP`; margin / free-margin checks per `concept.md`.
- **ATR SL/TP** from chart TF ATR(14) with multipliers, **min floor / max cap**, validate against **stops level** and **freeze level**.
- Spread filter, slippage / deviation input (stored; used next week).
- On new bar: if signal true, log **would-be** direction, volume, SL/TP prices, and skip send (or guard with `InpDryRun = true` default **or** simply no `CTrade` call yet — pick one approach and keep it until Week 4).

**Explicitly out of scope this week:** order send, retries, filling-mode branching beyond reading symbol properties into a struct for next week.

**Exit gate:** Compile once → Tester logs full hypothetical tickets with consistent SL/TP distances.

---

### Week 4 — Execution path (market orders)

**Deliverables**

- `TradeExecutor` (or equivalent): `CTrade`, magic, comment (`MRVE_BUY` / `MRVE_SELL`), **deviation**, **filling mode** from `SYMBOL_TRADE_FILLING_MODE` with simple fallback order per `concept.md`, **1–3 retries** on retcode failures where appropriate.
- Wire **buy at Ask / sell at Bid** only after all pre-checks pass.
- Remove dry-run (or set default `InpDryRun = false`) **only** when you are ready; until then default safe.

**Explicitly out of scope this week:** pending orders, grid, partial-close automation (partial closes “supported internally” can mean “don’t break if broker partials” — no new logic required).

**Exit gate:** Compile once → **demo or Tester** shows real or simulated fills (per your environment) with correct SL/TP attached.

---

### Week 5 — Trade limits, cooldown, and restart safety

**Deliverables**

- **State:** rebuild from `PositionsTotal()` filtered by magic + symbol on `OnInit`; track last deal time for **global cooldown**; `MaxTotalTrades` / `MaxBuyTrades` / `MaxSellTrades` per `concept.md`.
- **Permissions:** buy-only / sell-only / both from inputs.
- **Equity / balance** safety thresholds (simple: block new entries if below threshold).
- Ensure **one trade per direction** policy from `concept.md` is enforced before send.

**Explicitly out of scope this week:** AI, divergence, session filters beyond VWAP/HTF already defined.

**Exit gate:** Compile once → Tester scenarios for: restart with open position, cooldown blocking, max count blocking.

---

### Week 6 — Hardening and Phase 1 completion

**Deliverables**

- Tighten **“why no trade this bar”** to match all gates (signal, HTF, spread, risk, state, permissions).
- Re-read `concept.md` Gap Answered vs code: **no undocumented behavior**.
- Light cleanup: dead code removed, magic numbers moved to `Constants.mqh` only where it improves readability (avoid churn).
- Optional: single-page **Tester checklist** (you own testing): symbol, model, dates, inputs snapshot — kept in your notes or `concept.md` appendix, **not** a second codebase.

**Explicitly out of scope:** any new feature not listed in Phase 1 of `concept.md`.

**Exit gate:** Compile once → sign off Phase 1 engine; tag git / export `.ex5` as you prefer.

---

## 5. If you need to compress the schedule

Keep this **order**: **Week 1 → 2 → 3** never reorder (bar clock → signals → risk). **Week 4** before deep limit polish if you need early fills for integration confidence; merge **Week 5–6** only after execution is stable.

---

## 6. Reference

- **Spec and v1 rules:** `concept.md` (Formal v1, HTF EMA200, VWAP session, confirmation candle, risk, ATR, filling, logging, state).
- **Testing:** you handle methodology; this roadmap only requires a **clean compile** at each weekly boundary before your test session.
