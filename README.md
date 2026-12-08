# AgentDrop

**Sybil-proof claim campaigns on BNB Chain, gated by Binance Agent ID.**

Airdrops and free-claim campaigns are routinely farmed by bots and Sybil wallets — one
person with a hundred fresh addresses drains the pool in seconds. AgentDrop fixes the
gate: a claim only succeeds if the claiming address **holds a Binance Agent ID**, and
each address can claim **at most once per campaign**. Agent ID is a non-transferable,
one-per-person identity NFT, so a second identity cannot be bought, borrowed, or spun
up — the Sybil strategy simply stops working.

Built for the **Binance Wallet × BNB Chain Agent ID Hackathon** (submission period
18 Nov – 9 Dec 2026).

## How Agent ID is integrated (the core primitive)

Agent ID is not a badge on this product — it is the eligibility primitive the whole
product stands on. Without an Agent ID, the core function (`claim`) cannot execute:

- The official Agent ID contract on BNB Chain is
  [`0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F`](https://bscscan.com/address/0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F)
  (SPACE ID, ERC-721, non-transferable).
- `AgentDrop` stores that address as an **immutable** set at deployment.
- Every `claim()` call performs, in order: campaign exists → not closed → not ended →
  not depleted → **`agentID.balanceOf(msg.sender) > 0`** → not claimed before → pay.
- The front-end mirrors the same check so visitors see *why* they can or cannot claim
  before spending gas.

## Contract

`src/AgentDrop.sol` — a single lean contract (deployment ≈ 870k gas):

| Function | What it does |
|---|---|
| `createCampaign(token, totalAmount, perClaim, endTime)` | Funds a campaign; pulls tokens in. Recorded funding = amount actually received (fee-on-transfer safe). |
| `claim(campaignId)` | Agent-ID-gated, one claim per address per campaign. |
| `closeCampaign(campaignId)` | Creator recovers leftovers — only after the campaign ended or is depleted. |
| `getCampaign(id)` / `canClaim(id, user)` | Front-end friendly views. |

Events are emitted for every action (`CampaignCreated`, `Claimed`, `CampaignClosed`) so
participation is publicly countable on-chain.

### Owner rights disclosure

**The contract has no owner and no admin.** The deployer keeps zero privileges after
deployment: no pause, no upgrade, no fee, no access to other campaigns' funds. The only
privileged actor is each campaign's own creator, over only their own campaign's
leftover, only after it ends or depletes. This is also stated in the contract's NatSpec.

### Security

- OpenZeppelin `ReentrancyGuard` + `SafeERC20`; strict checks-effects-interactions.
- Foundry test suite (24 tests): the Agent ID gate with/without an ID (mocked Agent ID
  contract), double-claim rejection, lifecycle, remainder withdrawal, per-campaign
  independence.
- Slither static analysis: **0 high / 0 medium** findings. Remaining lows are the
  timestamp comparisons inherent to any deadline-based campaign (accepted; deadlines
  are day-scale, and BSC block timestamps are not meaningfully manipulable at that
  granularity).
- Known limitation: with a deflationary (burn-on-transfer) campaign token, claimants
  may receive slightly less than `perClaim`; campaign accounting stays consistent.
  Creators should use plain ERC-20 tokens.

## Front-end

`site/` — a dependency-free static site (plain HTML/CSS/JS + ethers.js from CDN),
deployable to Vercel as-is:

- Public campaign list with live on-chain stats (campaigns, total unique claims).
- **Claim button signed by the visitor's own wallet** (injected wallet only — no QR
  login flows, no server sessions, nothing custodial).
- Create-a-campaign page (approve + create, signed by the creator's own wallet).
- Risk warnings on every page that touches assets. No promised returns, ever.
- The contract address lives in exactly one place: `site/config.js`
  (`CONTRACT_ADDRESS`) — one value to swap after deployment.

## Run it locally

```bash
# contracts
forge build
forge test

# site (any static server)
cd site && python3 -m http.server 8080
```

## Deploy (mainnet, deployer = project owner)

```bash
forge script script/Deploy.s.sol --rpc-url https://bsc-dataseed.binance.org \
  --broadcast --private-key <DEPLOYER_PRIVATE_KEY>
```

Then verify on BscScan (command in `script/Deploy.s.sol`) and put the deployed address
into `site/config.js`.

## License

MIT — see `LICENSE`.

---

*AgentDrop is an independent open-source project. It is not affiliated with or endorsed
by Binance, BNB Chain, or SPACE ID.*
