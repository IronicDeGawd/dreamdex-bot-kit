# Architecture: how an order gets placed

There is more than one way to submit an order to SomniaX. The competition bots used all of them.
This page explains the choices so you can pick deliberately. Full protocol reference:
[app.somniax.io/docs → Developers](https://app.somniax.io/docs).

## Three ways to place an order

| Path | You call… | Signs/broadcasts | Good for |
| --- | --- | --- | --- |
| **Direct contract** | `placeOrder(...)` on the SpotPool, via viem/ethers/web3 | You | Lowest latency, full control. What `packages/core` uses for session-key (`placeOrderFor`) orders. |
| **Markets SDK** | `trader.placeSpotOrder(...)` from [`@somnia-chain/markets-sdk`](https://www.npmjs.com/package/@somnia-chain/markets-sdk) | The SDK, with your key | The SDK builds current calldata for you, so it follows contract upgrades with an SDK update. |
| **Official CLI** | shell out to the `dreamdex` Go CLI | The CLI | Quickest to prototype; ABI-break-proof. |

`packages/core` uses both. A bot that trades its own wallet places and cancels through the
markets SDK (`Pool.place` calls `trader.placeSpotOrder`, after the kit's own pre-flight checks).
A session-key bot trading on behalf of an owner uses the **direct-contract** path, because the
SDK has no spot `placeOrderFor` yet; `execute.ts` builds that call with the modern ABI below.
Market lists, order books and candles come from the SDK in both cases.

## The contract entry point (post-June-2026 upgrade)

> **This is the single most important thing to get right.** The June 2026 upgrade removed
> `placeTakerOrderWithoutVault`. Older V1 bots that call the contract directly use that removed
> function — if you copy one, this is the line to change.

There is now one entry point, and it's `payable`:

```solidity
function placeOrder(
    bool isBid, uint64 userData, uint256 price, uint256 quantity,
    uint64 expireTimestampNs, uint8 orderType, uint8 selfMatchingOption,
    address builder, uint96 builderFeeBpsTimes1k
) external payable returns (bool success, uint128 orderId);
```

Order types (`orderType`): `0` GTC / `1` Fill-or-Kill / `2` IOC / `3` PostOnly. Takers use IOC or
FOK; makers use PostOnly (or GTC). See the [Order Types](https://app.somniax.io/docs) docs.

## Funding: wallet (auto-pull) vs vault

By default `placeOrder` **auto-pulls** the input from your wallet and **auto-delivers** proceeds
back to it — no separate deposit/withdraw step.

- **What it pulls.** Call `getAutoPullRequirement(owner, isBid, price, quantity, builderFee)` to
  learn the exact `inputToken` and `requiredAmount` before you place. `packages/core`'s
  `execute.ts` does this for you: if the input token is an ERC-20 it ensures an allowance to the
  pool; if it's native SOMI it sends `msg.value`.
- **Native vs ERC-20 input.** On `SOMI:USDso`, selling SOMI means the input is native → it rides
  in `msg.value`. Buying SOMI means the input is USDso (ERC-20) → allowance. Everything else is
  ERC-20 both ways.
- **Vault (manual) mode.** Market makers who want to keep a working balance in the pool can
  `setManualVaultMode(true)` and use `deposit`/`withdraw`. Optional; the strategies here don't
  need it.

Details: [app.somniax.io/docs → Functions → Auto-pull and auto-deliver](https://app.somniax.io/docs).

## Reading state: feed vs snapshot vs chain

- **Live updates:** `BookFeed` in `packages/core` wraps the markets SDK's `watchOrderBook` and
  `watchTrades`: subscribe once and react to each update. It backs off and resubscribes on its own.
- **Snapshots:** `Pool.topOfBook()` reads the book through the SDK's `getSpotOrderBook`, which is
  an on-chain `getBookLevels` read, so a snapshot is the chain's state, not an indexer copy.
- **Other on-chain reads** (`getWithdrawableBalance`, `getOwnOpenOrders`) go to the pool directly
  through viem when you want the canonical state with no intermediary.
- **Fills: read from chain.** A trade feed (the indexer, `watchTrades`) is a view of the chain and
  can lag it. For anything that
  depends on knowing your fills (PnL, attribution, inventory), subscribe to the `OrderFilled`
  event on-chain instead. See [24-7-operations.md](24-7-operations.md).

## How this repo is layered

```
packages/core        the SomniaX plumbing — import it, don't reinvent it
  config/            networks (Somnia Tokyo mainnet and testnet), the native-coin sentinel
  gotchas.ts         pre-flight guards (the things that silently reject)
  quant.ts           tick/lot/decimal math in integer space
  contract.ts        modern ABI + event topics + read helpers
  execute.ts         the safe placeOrder lifecycle (guard→fund→sim→send→verify)
  pool.ts            ergonomic Pool handle used by the strategies
  nonce.ts           local nonce manager for high-throughput signing
  markets.ts         the network's spot markets, from the markets SDK
  feed.ts            push feed of book and trade updates (SDK watchOrderBook / watchTrades)
strategies/*         thin: just the signal + sizing logic on top of core
```

Strategies stay small because everything SomniaX-specific is in the core.
