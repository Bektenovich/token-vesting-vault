# Token Vesting Vault
A Solidity vault for teams and investors that releases funded ERC-20 allocations over time.

## Vesting example
For 1,000 tokens, a 12-month cliff and 48-month total duration:

| Month | Vested tokens |
|---|---:|
| 0–11 | 0 |
| 12 | 250 |
| 24 | 500 |
| 36 | 750 |
| 48 | 1000 |

## Run locally
Install Node.js 22, then run `npm install`, `npm test` and `npm run coverage`. Tests include boundary times, installments, revocation, permissions, surplus withdrawal, transfer and seeded randomized checks. Coverage and test results have not yet been measured in this environment; run the commands to obtain real results.

## Security model
The owner creates funded schedules, revokes revocable allocations and withdraws surplus. Anyone can trigger a payout, but only the current beneficiary receives it. Only the beneficiary can transfer a schedule. Revocation freezes vesting and preserves earned tokens. A malicious owner or stolen owner key can revoke revocable schedules and withdraw surplus, but cannot withdraw reserved vested funds through the vault API. Use a multisig owner in production. SafeERC20, checks-effects-interactions and ReentrancyGuard protect token transfers; Math.mulDiv avoids intermediate multiplication overflow. Allocation checks prevent overpromising.

## Limitations
Only standard, non-rebasing, non-fee-on-transfer ERC-20 tokens are supported. Malicious or pausable tokens may prevent payouts. Schedule transfer uses a linear search; very large beneficiary lists can be expensive. This is educational code, not independently audited. No Sepolia deployment is claimed.

## Additional verification
Run `node examples/reference-calculations.cjs` to check the standalone mathematical reference model. This does not execute the Solidity contract or replace the contract test suite. See [manual verification checklist](docs/manual-verification.md) for demonstration scenarios.
