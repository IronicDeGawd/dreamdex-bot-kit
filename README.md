# somniBot Kit

Build automated trading bots on [SomniaX](https://app.somniax.io/docs) — the on-chain
central-limit order book (CLOB) on [Somnia](https://somnia.network). This kit gives you a
shared client library, five runnable strategies, operations docs for running a bot
24/7, and the sanitized source of the top bots from the first SomniaX alpha trading
competition.

> **For competent TS / Python devs, zero prior SomniaX knowledge required.** Everything on
> the SomniaX protocol itself is documented at **[app.somniax.io/docs](https://app.somniax.io/docs)** —
> this repo does not rewrite the docs, it links to them and shows you working code.

---

## What's inside

| Path | What it is |
| --- | --- |
| [`packages/core`](packages/core) | Shared client — auth, REST, WebSocket, order execution, gotcha guards, nonce manager. TypeScript **and** Python. Every strategy imports it. |
| [`packages/backtest`](packages/backtest) | Bar-by-bar backtest engine (`SimPool`, fill model, metrics). Drive it with `npm run backtest` — see [docs/backtesting.md](docs/backtesting.md). |
| [`strategies/`](strategies) | Start with [`starter`](strategies/starter) — the simplest bot, where you edit one `decide()` function. Then full strategies: [market-making](strategies/market-making), [grid](strategies/grid), [momentum](strategies/momentum), [mean-reversion](strategies/mean-reversion), [twap](strategies/twap) (execution algo), and [ensemble](strategies/ensemble) (modular ensemble + optional LLM). Each is clone → configure → run, with its own README explaining the trade-offs. |
| [`strategies/ec-*`](strategies) | The same idea on **event contracts** — binary Up/Down markets on BTC and ETH price, trading on the same order book through a different SDK: [ec-starter](strategies/ec-starter), [ec-maker](strategies/ec-maker), [ec-passive](strategies/ec-passive), [ec-laddering-bot](strategies/ec-laddering-bot), [ec-oracle-follow](strategies/ec-oracle-follow), [ec-settlement](strategies/ec-settlement). They share the repo and the Railway entrypoint with the spot bots and nothing else; see [docs/event-contracts.md](docs/event-contracts.md) first, because the sharp edges are different. |
| [`strategies/perp-*`](strategies) | **Perpetual futures** on Somnia Tokyo, testnet and mainnet: [perp-starter](strategies/perp-starter), [perp-maker](strategies/perp-maker), [perp-funding](strategies/perp-funding), [perp-guard](strategies/perp-guard). They can trade your SomniaX account through a bot key you link in the app, which can place and cancel orders but never withdraw; see [docs/perps.md](docs/perps.md). |
| [`docs/`](docs) | The bot-specific knowledge the protocol docs don't cover: [getting started](docs/getting-started.md), [architecture](docs/architecture.md), [gotchas](docs/gotchas.md), [backtesting](docs/backtesting.md), [running 24/7](docs/24-7-operations.md), [session keys](docs/session-keys.md) (run a bot with a hot key that can't withdraw funds), [Railway deploy](docs/railway.md), [event contracts](docs/event-contracts.md), [perps](docs/perps.md). |
| [`advanced/batch-7702`](advanced/batch-7702) | A **technique demo** (not a trading strategy): how to use EIP-7702 to batch multiple actions into a single transaction. |
| [`tools/edge-analytics`](tools/edge-analytics) | An **analysis tool** (not a bot): measures whether a maker actually has an edge — captured spread vs adverse selection vs transactions-per-fill — from your own fills. Methodology in [docs/measuring-edge.md](docs/measuring-edge.md). |
| [`skills/`](skills) | [Agent Skills](skills) so an AI coding agent can build SomniaX bots with the right context: a general [`somnia`](skills/somnia) skill and a [`somnibot`](skills/somnibot) skill (the core API, gotchas, and session keys). |

The old competition-bot examples were removed because they used the legacy dreamDEX API, which is being switched off; build on [`strategies/`](strategies) and the [Markets SDK](https://www.npmjs.com/package/@somnia-chain/markets-sdk) instead.

## The one thing to know before you start

SomniaX upgraded its spot contracts (June 2026). If you are reading older bot
code (including the legacy competition bots), it will call **`placeTakerOrderWithoutVault`** — that
function is **removed**. There is now a single entry point:

```solidity
function placeOrder(
    bool isBid, uint64 userData, uint256 price, uint256 quantity,
    uint64 expireTimestampNs, uint8 orderType, uint8 selfMatchingOption,
    address builder, uint96 builderFeeBpsTimes1k
) external payable returns (bool success, uint128 orderId);
```

`placeOrder` is now `payable` and **pulls funds from your wallet automatically** (auto-pull) —
no separate deposit step for the common case. Everything in `packages/core` and `strategies/`
uses this modern signature. See [docs/architecture.md](docs/architecture.md) for the funding
model and [docs/gotchas.md](docs/gotchas.md) for the full list of things that will bite you.

## Quick start

**Fastest path — a bot running in ~60s:**

```bash
git clone <this repo> && cd somnibot-kit
npm install
npm run quickstart                # 3 questions → writes a safe dry-run .env
npm run dev -w starter            # runs in DRY_RUN: logs orders, sends nothing
```

`quickstart` defaults to the [`starter`](strategies/starter) strategy — the
simplest bot, where you edit **one function** (`decide()`) and the harness does
the rest. Watch the dry-run logs, then edit `.env` to add your own funded key and
set `DRY_RUN=false`.

**Manual setup** (any strategy):

```bash
git clone <this repo> && cd somnibot-kit
npm install                       # installs the workspace: core + all TS strategies

cp .env.example .env              # add your PRIVATE_KEY, keep NETWORK=testnet
```

**Verify your setup first** — this read-only check prints your wallet, balances, and the live
order book for every market. No transactions, no risk:

```bash
npx tsx scripts/doctor.ts
```

Then run a bot. Every strategy defaults to **`DRY_RUN=true`** — it logs exactly what it *would*
do without sending anything. Watch it, then set `DRY_RUN=false` in `.env` to go live:

```bash
npm run dev -w market-making      # or: grid · momentum · mean-reversion · twap · ensemble
```

**Backtest first** (no private key required — historical candles + simulated fills):

```bash
npm run backtest -- review --symbol WETH:USDso --interval 5m --days 7
npm run backtest -- run momentum --days 3 --quiet
```

See [docs/backtesting.md](docs/backtesting.md) for the full CLI, cost model, and how to add an adapter.

**Python** (same strategies, on the Python core):

```bash
cd strategies/market-making/python
pip install -r requirements.txt   # installs packages/core-py (web3)
cp .env.example .env
python -m bot
```

Start on the **Somnia Tokyo testnet** (`NETWORK=testnet`, chain `50383`) with small size before
you touch Somnia Tokyo mainnet (`NETWORK=mainnet`, chain `50321`).
New to all this? Read [docs/getting-started.md](docs/getting-started.md) end to end.

**Deploy on Railway (24/7 worker, no local Node):** see [docs/railway.md](docs/railway.md).

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/pE6EIF)

### Helper scripts

Small read-only / cleanup utilities in [`scripts/`](scripts) (run with `npx tsx scripts/<name>.ts`):
`doctor.ts` (setup + balance check), `operator-setup.ts` (one-time [session-key](docs/session-keys.md) setup), `inspect-and-clean.ts` (list & cancel any open orders; `POOL=0x<pool>` works without the indexer),
`one-ioc.ts` (place a single IOC order to test the full lifecycle), `backtest.ts` ([historical replay](docs/backtesting.md) — also `npm run backtest`),
`order-history.ts` (market-wide order + fill history for a time window, from the markets indexer — `SYMBOL=USDC.e:USDso FROM=2026-10-02 npx tsx scripts/order-history.ts`).

## Networks

SomniaX trades on Somnia Tokyo. `NETWORK` picks one of its two networks:

| | `NETWORK=mainnet` (Somnia Tokyo) | `NETWORK=testnet` (Somnia Tokyo testnet) |
| --- | --- | --- |
| Chain ID | `50321` | `50383` |
| Native coin | SOMI | STT |
| RPC | `https://api.tokyo.infra.mainnet.somnia.network` | `https://api.hideki.infra.testnet.somnia.network` |
| Markets indexer | `https://tokyo-prd.smk.somnia.host/v1/graphql` | `https://hideki-dev.smk.somnia.host/v1/graphql` |
| Explorer | [explorer.somnia.network/tokyo](https://explorer.somnia.network/tokyo) | [explorer.testnet.somnia.network/tokyo](https://explorer.testnet.somnia.network/tokyo) |

Market lists, order books and candles come from
[`@somnia-chain/markets-sdk`](https://www.npmjs.com/package/@somnia-chain/markets-sdk), which reads
the chain and the indexer; there is no separate REST API. The core looks pool addresses up in
that market list at runtime, so don't hard-code them in your own strategy;
`npx tsx scripts/doctor.ts` lists the network's markets.
`RPC_URL`, `WS_RPC_URL` and `INDEXER_URL` override the defaults; set the first two together, and
the bot sends every transaction to that node instead of the public network.

**Moving from an older version of this kit:** `NETWORK=mainnet` used to mean the old SomniaX
network (chain `5031`) and `NETWORK=testnet` the Shannon testnet (`50312`). This kit no longer
reaches either, so `inspect-and-clean.ts` and a bot's shutdown cancel only Somnia Tokyo orders.
Cancel anything still resting on the old network with a client that targets it before you
switch, and keep `NETWORK` pointed at the network whose orders you mean to manage. A setup that
set only `RPC_URL` to trade through its own node now needs `WS_RPC_URL` for the same node too:
orders go through the markets SDK, which uses the WebSocket, and the kit refuses to send them
to the public endpoint instead. With `RPC_URL` alone, session-key orders, cancels and cleanup by
`POOL` still work.
The `ec-*` Event Contracts bots made the same move, and their `VENUE_ID` changed with it;
[docs/event-contracts.md](docs/event-contracts.md#networks) says what to do with positions on the
old networks.

## License & disclaimer

Licensed under the [MIT License](LICENSE) (© DreamDEX S.A.).

Please read the [**Legal Disclaimer**](DISCLAIMER.md) before using anything here. In short: this is
educational reference code — **not financial advice, and not audited.** Any strategy can lose funds.
You are responsible for the keys you load, the parameters you set, and the orders you sign. Test on
testnet first.
