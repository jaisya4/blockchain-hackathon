# PayLink: stablecoin payment requests with escrow on Avalanche

Track: Payments & Fintech. Freelancers and small businesses send a payment link, the client pays in stablecoin,
funds wait in escrow, and the client releases them when satisfied. No card fees, no multi-day settlement.

## How it works
1. Payee creates a request (amount, memo, deadline, optional allowed payer) and shares the link.
2. Payer approves the token and funds the request. Money sits in the `PayLink` contract.
3. Payer releases funds to the payee (0.5% protocol fee, capped at 1%).
4. If the payer never releases, they can reclaim funds after the deadline. The payee can refund early.

## Project layout
- `contracts/PayLink.sol`: escrow contract (OpenZeppelin SafeERC20, ReentrancyGuard, Ownable)
- `contracts/MockUSDC.sol`: test stablecoin with a faucet (Fuji only)
- `test/PayLink.js`: unit tests
- `scripts/deploy.js`: deploys both contracts and writes `frontend/config.js`
- `frontend/`: static web app (ethers v6, works with Core Wallet)

## Deploy to Fuji (meets the hackathon requirement)
```bash
npm install
cp .env.example .env        # paste a THROWAWAY wallet's private key
# Fund that wallet with test AVAX: https://build.avax.network/console/primary-network/faucet
npm test
npm run deploy:fuji         # prints contract addresses + explorer links
npm run serve               # open http://localhost:3000
```
Save the printed PayLink address; judges will want it. Verify it on https://testnet.snowtrace.io.

## Demo script (2 minutes)
1. Connect Core Wallet (A), click "Get 1,000 test mUSDC", create a 150 mUSDC request, copy the link.
2. Open the link with a second wallet (B), click "Pay now" (approve, then fund).
3. B clicks "Release to payee". Wallet A's balance rises by 149.25 mUSDC.

## Scaling roadmap
- Index `Created/Funded/Released` events (The Graph or a small Node indexer) instead of scanning on-chain.
- Gasless payments with ERC-2771 meta-transactions so users never hold AVAX.
- Real USDC on mainnet, recurring payments, payroll splits, dispute arbitration, fiat on/off-ramp partners.
- Dedicated Avalanche L1 if volume warrants it.

## Security notes
Prototype, not audited. Do not use with real funds. Never commit `.env` or share your seed phrase.
