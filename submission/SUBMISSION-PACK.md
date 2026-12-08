# AgentDrop — Submission Pack (DRAFT, prepared 7 Dec 2026 evening)

Submission deadline: **Wed 9 Dec 2026, 16:00 WITA** (Binance support announcement /
official submission form — re-open the announcement page tomorrow morning and copy
every field from the live form into the checklist below before filling).

## Project name

**AgentDrop**

## One-paragraph description (submission-ready)

> AgentDrop is an open-source claim-campaign protocol on BNB Chain that bots cannot
> farm. Anyone can fund a campaign with an ERC-20 token, but the contract only pays
> addresses that hold a Binance Agent ID — checked on-chain against the official Agent
> ID contract on every claim — and each Agent ID address can claim at most once per
> campaign. Because Agent ID is non-transferable and one-per-person, the classic Sybil
> playbook (hundreds of fresh wallets draining a drop in seconds) simply stops working.
> The contract has no owner and no admin; campaign creators recover only their own
> leftovers after a campaign ends. A public site lists live campaigns and on-chain
> stats, claims are signed by each visitor's own wallet, and every action is emitted
> as an event so participation is transparently countable.

## Agent ID integration explanation (for the 30% integration-depth rubric)

- Agent ID is the **eligibility primitive**, not decoration: the core function
  `claim()` reverts with `NoAgentID` unless
  `agentID.balanceOf(msg.sender) > 0` on the official contract
  `0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F`.
- The Agent ID address is an **immutable** set at deployment — it cannot be swapped
  or weakened later by anyone, including the deployer.
- The one-claim-per-address rule only has meaning because Agent ID is
  non-transferable and one-per-person: identity uniqueness is inherited from Agent ID
  itself rather than re-implemented.
- The front-end performs the same `balanceOf` check read-only, so users learn whether
  they are eligible (and why) before paying gas; the `canClaim` contract view mirrors
  all claim conditions.
- Every successful claim is by definition an interaction from a unique Agent ID
  address, emitted as a `Claimed` event — exactly the metric the Growth Award counts.

## Field checklist (fill from the live form tomorrow)

| # | Field | Status |
|---|---|---|
| 1 | Project name | ✅ "AgentDrop" |
| 2 | Project description | ✅ drafted above |
| 3 | Deployed contract address (BNB Chain) | ⛔ BLOCKED — deploy tomorrow |
| 4 | BscScan verified-source link | ⛔ BLOCKED — after deploy + verify |
| 5 | Live product / site URL | ⛔ BLOCKED — Vercel deploy tomorrow (after config swap) |
| 6 | Public GitHub repo URL | ⛔ BLOCKED — push tomorrow |
| 7 | Agent ID integration explanation | ✅ drafted above |
| 8 | Prize recipient address | ⛔ BLOCKED — **Falken decision #3** |
| 9 | First campaign (token + amount) | ⛔ BLOCKED — **Falken decision #2** (contract is live-ready; candidates already in his Agentic Wallet: USDT, AGC, IMPRINT — see STATUS) |
| 10 | Deploy wallet / route confirmation | ⛔ BLOCKED — **Falken decision #1** (see STATUS deploy routes) |
| 11 | Team / contact info | ⚠️ Prepare tomorrow from the live form (Falken's details — he fills or approves) |
| 12 | Logo / screenshots | ⚠️ Take from the live site tomorrow after deployment |
| 13 | Community Promotion: X post published + form with post link | ⚠️ Draft ready below; Falken posts himself tomorrow |

## Community Promotion — X post DRAFT (Falken posts himself; do not post for him)

> Every airdrop has the same enemy: one person with 100 wallets. 🤖
>
> I built AgentDrop for the #BinanceWalletHackathon — claim campaigns on BNB Chain
> that only Agent ID holders can claim. One person, one ID, one claim. Bots get
> rejected by the contract itself.
>
> Live now: [SITE URL]
> Contract: [BSCSCAN LINK]
> Open source: [GITHUB LINK]
>
> If you hold an Agent ID, the first campaign is open — claim yours. 👇
> #AgenticWallet

(Replace the three bracketed links tomorrow after deploy. Keep it to one post; submit
its link through the official Community Promotion form.)
