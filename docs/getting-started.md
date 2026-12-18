# Getting Started

This walks you from an empty wallet to a running bot. It assumes you can read TypeScript or
Python but know nothing about SomniaX yet. The protocol itself is documented at
**[app.somniax.io/docs](https://app.somniax.io/docs)** — start with its
[Quick Start](https://app.somniax.io/docs) if you want the raw curl/CLI walkthrough.

## 1. Prerequisites

- Node 24+ (for the TypeScript strategies) and/or Python 3.11+ (for the Python ones).
- A funded EVM wallet. **Start on the Somnia Tokyo testnet** (`NETWORK=testnet`, chain `50383`),
  the network behind the [SomniaX testnet app](https://app.testnet.somniax.io); its gas coin is STT.
- Your private key. For anything past testnet, use an encrypted keystore — see
  [Key handling](#5-key-handling).

## 2. Install

```bash
git clone <this repo> && cd somnibot-kit
npm install        # installs the workspace: core + all TS strategies
```

## 3. Configure

Copy the root env template, then each strategy has its own knobs:

```bash
cp .env.example .env
# edit .env: set PRIVATE_KEY and keep NETWORK=testnet
```

`PRIVATE_KEY` and `NETWORK` are read from your environment; strategy-specific settings live in
each strategy's `.env.example`.

## 4. Fund the bot

SomniaX has two funding models (details in [architecture.md](architecture.md)):

- **Wallet funding (default).** `placeOrder` pulls the input straight from your wallet at
  execution time (auto-pull). You just need the tokens in your wallet, plus a one-time ERC-20
  approval to the pool — the strategies handle the approval for you. This is the path all the
  example strategies use.
- **Vault funding (optional).** Pre-deposit into the pool's vault and trade against that balance.
  Only needed for specific market-making setups.

You need the **base** or **quote** token of the market you want to trade, plus the native coin
for gas (STT on the testnet, SOMI on mainnet). The strategies default to the network's native-coin
market, `STT:USDso` on the testnet and `SOMI:USDso` on mainnet. On mainnet, a stable/stable pair
like `USDC.e:USDso` is a lower-risk place to start (hold some USDso).
`npx tsx scripts/doctor.ts` lists the network's markets with their books and your balances; on
7 December 2026 the testnet had
`STT:USDso`, `WETH:USDso` and `WBTC:USDso`, and mainnet `SOMI:USDso`, `USDC.e:USDso`,
`USDT:USDso`, `WETH:USDso` and `WBTC:USDso`.

## 5. Run

Every strategy defaults to **`DRY_RUN=true`** — it logs exactly what it *would* do without
sending a transaction. Watch it for a while, then flip `DRY_RUN=false`.

```bash
npm run dev -w market-making      # or grid / momentum
```

**A quiet bot is not a broken bot.** `starter`, `market-making` and `twap` act every tick, so
they log constantly. `grid`, `momentum` and `mean-reversion` only act when the market gives
them a reason to — a grid step has to be crossed, an indicator window has to fill. Those three
print a status line every 30s saying what they're seeing and what they're waiting for:

```
[grid …] mid=0.099550 anchor=0.099550 | buy when ask ≤ 0.099251 | 0 lot(s), sell when bid ≥ 0.099849 | inventory $0.00 realized $0.00
[momentum …] warming up 7/20 samples — no signal yet
```

Change the interval with `STATUS_LOG_MS` (ms), or set `STATUS_LOG_MS=0` to turn the lines off.
Real events (orders, fills, errors) are never throttled.

For Python strategies:

```bash
cd strategies/market-making/python
pip install -r requirements.txt
cp .env.example .env
python -m bot
```

## 6. Key handling

- **Never commit a key.** `.env`, `*.key`, and `keystore.json` are git-ignored here — keep it
  that way.
- Prefer an **encrypted keystore** over a raw `PRIVATE_KEY` for real funds (e.g. ethers'
  `Wallet.fromEncryptedJson` / a web3 keystore), so the raw key never sits in an env file.
- **Strongest option: session keys.** Run the bot with an *operator* key that can place/cancel
  orders but **cannot withdraw funds** — so a compromised server can't drain you. See
  [session-keys.md](session-keys.md).
- Use a **dedicated bot wallet** with only the capital you're willing to automate — not your main
  wallet.

## Next

- [architecture.md](architecture.md) — how orders actually get placed, and the choices you have.
- [gotchas.md](gotchas.md) — read this before you go live. It's the list of things that silently
  reject or revert an order.
- [24-7-operations.md](24-7-operations.md) — running a bot continuously: auth refresh, nonces,
  reconnects, throughput.
