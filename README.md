# HB Outliners — Smart Contracts

Open source Solidity contracts powering the on-chain economy of
[HB Outliners](https://hboutliners.com), a classic 2D MMORPG reborn on the
[BASE](https://base.org) L2 blockchain.

This repository contains **only** the smart contract layer. The game client
and server live in a separate, currently private repository — see the
[Whitepaper, section 17](https://hboutliners.com/whitepaper.html#risks) for
the full open source roadmap.

---

## Live Deployments — BASE Mainnet (chain ID 8453)

| Contract | Address | Standard |
|---|---|---|
| **HBUCKSToken** | [`0xa0bB21bE948e6d2EdD8Fa104ea2f19e214ff1307`](https://basescan.org/token/0xa0bB21bE948e6d2EdD8Fa104ea2f19e214ff1307) | ERC-20 |
| **HelbreathItems** | [`0x4740bE454CD1E29b770d7769d83c180343ADEa6e`](https://basescan.org/token/0x4740bE454CD1E29b770d7769d83c180343ADEa6e) | ERC-721 |
| **TeamVesting** | [`0xD2fB5D21bC62f49306C786cC98e946125251Bca5`](https://basescan.org/address/0xD2fB5D21bC62f49306C786cC98e946125251Bca5) | Custom |
| **Bridge / Deployer wallet** | [`0x76423A48C109E11c82dEBb6A3c2C99A2bF24090f`](https://basescan.org/address/0x76423A48C109E11c82dEBb6A3c2C99A2bF24090f) | EOA |

All three contracts are **verified on BaseScan and Sourcify**. The bytecode
on chain matches `src/*.sol` in this repo.

> ⚠️ **v1 contracts are deprecated and unsafe.** On 2026-04-07 the original
> bridge wallet private key was accidentally committed to a public GitHub
> repository for ~3 hours. A drain bot stole 0.0055 ETH from the bridge
> wallet before the key was rotated. The team responded by:
>
> 1. Rotating the bridge wallet to a fresh key (`0x76423A48...`).
> 2. Redeploying all three contracts with v2 security hardening:
>    `ReentrancyGuard`, `Pausable`, `MIN/MAX_MINT_FEE` bounds, zero-address
>    mint guards, URI lock on metadata, burn approval checks, and
>    full event emission on every admin action.
> 3. Adding a `gitleaks` pre-commit hook + RULE ZERO push policy in the
>    main repository to prevent recurrence.
>
> The full incident postmortem is in the whitepaper. The v1 addresses
> (`0x477812C1...`, `0x31519432...`, `0xBd416eC0...`, bridge wallet
> `0x7d9BB888...`) are abandoned. Do not interact with them.

---

## What's in here

```
src/
  HBUCKSToken.sol      - ERC-20 in-game currency, 1B hard cap, bridge-only mint
  HelbreathItems.sol   - ERC-721 item NFTs, ERC-2981 royalty, $5 mint fee
  TeamVesting.sol      - 10% unlock + 6mo linear vesting for team allocation
scripts/
  deploy.ts            - One-shot deployment of all 3 contracts
  grant-roles.ts       - Re-grant MINTER_ROLE / BRIDGE_ROLE if rotated
  verify-deployment.ts - Read-only sanity check (roles, supply, fees)
  withdraw-fees.ts     - Admin script: pull NFT mint fees from contract balance
  check-balances.ts    - Read-only: bridge wallet balance, contract balances
  check-token-uri.ts   - Read-only: dump tokenURI for a given NFT id
  deployed-addresses.json - Canonical source of truth for live addresses
hardhat.config.ts      - Hardhat config (Solidity 0.8.26, EVM cancun, base-mainnet network)
package.json           - Hardhat + OpenZeppelin v5 + ethers + dotenv
.env.example           - Template for local secrets — copy to .env, fill in
```

---

## Tokenomics in one paragraph

Total supply is hard-capped at **1,000,000,000 HBUCKS** (18 decimals). 90% of
supply (900M) lives in a server-side **distribution pool** that pays out to
players via mob loot drops, NPC sell-back, quests and skill rewards. Drops
scale by `multiplier = sqrt(poolRemaining / 900_000_000)` so the pool can
never inflate beyond zero. The remaining 10% (100M) is the **team treasury**:
10% unlocks immediately, the other 90% vests linearly over 6 months. When a
player buys from an NPC, 70% of the spend recycles into the pool and 30% goes
to the team. The same 70/30 split applies to the 5% fee on player-to-player
trades. Players can export HBUCKS to BASE as ERC-20 via the off-chain bridge,
and import them back the same way; the on-chain mint is gated by `BRIDGE_ROLE`
and the supply cap is enforced by `HBUCKSToken.mint()`. The conservation
invariant is `Pool + Team + InGame + OnChain = 1,000,000,000` and the server
enforces it every tick.

---

## NFT system in one paragraph

Items earned in the world (weapons, armor, shields, accessories) can be
exported to BASE as **ERC-721 tokens** for a **$5 USD mint fee** (paid in
ETH at the current spot, manually adjusted today and Chainlink-oracle in the
roadmap). Each NFT carries the full state of the in-game item: type, color,
special properties, durability current/max, level requirement, related skill,
quality tier. The metadata is hosted at
`https://hboutliners.com/nft/<tokenId>.json` and the image is a 512×512
pre-rendered card that bakes the original 32×32 sprite at 8x nearest-neighbor
scale with a tier-colored frame and drop shadow. Holders can burn an NFT
back via the bridge to recover the original item in-game with full state
preserved. Royalties (`ERC-2981`) are 5% on secondary marketplace sales,
paid to the team wallet.

---

## Build & test locally

Requires Node.js 18+ and a BASE wallet with some ETH (mainnet) or BASE
Sepolia ETH (testnet, free from the Coinbase faucet).

```bash
git clone https://github.com/kmanus88/hb-outliners-contracts.git
cd hb-outliners-contracts
npm install
cp .env.example .env
# Fill in DEPLOYER_PRIVATE_KEY, BASESCAN_API_KEY, BRIDGE_WALLET_ADDRESS
npx hardhat compile
npx hardhat test       # if tests are added
```

To deploy to BASE Sepolia testnet:
```bash
npm run deploy:base-sepolia
```

To deploy to BASE Mainnet (real money — read the script first):
```bash
npm run deploy:base-mainnet
```

---

## Security

The contracts use [OpenZeppelin v5](https://docs.openzeppelin.com/contracts/5.x/)
reference implementations and follow the **checks-effects-interactions** pattern
on all external entry points. They are **not** formally audited by a third party
firm — the team welcomes responsible disclosure of any security findings via
GitHub Issues on this repository.

Specific hardenings beyond OpenZeppelin defaults:

- `ReentrancyGuard` on every external mutation in `HelbreathItems`
- `Pausable` on both the ERC-20 and the NFT contract — the team can stop the
  world if a critical bug is found
- `MIN_MINT_FEE` (0.0005 ETH) and `MAX_MINT_FEE` (0.05 ETH) bounds on
  `setMintFee()` — even a compromised admin key cannot trap users with absurd
  fees or accidentally let users mint for free
- Zero-address mint guards on `HBUCKSToken.mint()` and `HelbreathItems.mint()`
- `_uriLocked` mapping in `HelbreathItems` — a forward-compatible guard so
  the team cannot rug-pull NFT metadata after mint, even if URI editing is
  added in a future version
- `setApprovalForAll` requirement before the bridge can burn an NFT on the
  player's behalf — the bridge does not have unilateral burn power
- `Ownable` separated from `BRIDGE_ROLE` so the day-to-day mint key can be
  rotated without re-deploying contracts

---

## License

[MIT](LICENSE) — do whatever you want with the contracts. Attribution is
appreciated but not required.

## Links

- **Game website:** https://hboutliners.com
- **Whitepaper:** https://hboutliners.com/whitepaper.html
- **Web3 bridge UI:** https://hboutliners.com/bridge/
- **Game client download:** https://hboutliners.com/HBOutliners.zip
