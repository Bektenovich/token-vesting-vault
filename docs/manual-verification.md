# Manual verification

Run `npm test` before the demonstration. Record actual results separately.

| Scenario | Expected result |
|---|---|
| Before cliff | No tokens available |
| At cliff | Accrued allocation becomes available |
| After duration | Full allocation vested |
| Repeat claim | No double payment |
| Unauthorized revocation | Revert |
| Surplus withdrawal | Reserved funds remain protected |

Review external token calls using https://docs.soliditylang.org/en/latest/security-considerations.html. These are expected outcomes, not executed test results.
