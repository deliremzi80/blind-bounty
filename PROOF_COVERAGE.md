# Proof Coverage Matrix — BlindBounty

- **Lean Compiler:** `Lean 4.36.0` (`x86_64-w64-windows-gnu`, commit `611c117bfaf7b7ae1cfcf246ce6fba31e8f509e9`)
- **Proof File:** `lean/BlindBountyProof.lean` (zero external dependencies, zero `sorry`, zero `native_decide`, zero custom axioms)
- **Executable Harness:** `contracts/test/BlindBountyModel.t.sol` (`Solc 0.8.24`, Foundry `forge test`: 6/6 passed, 256 fuzz runs)

| Theorem | Source Location | Property Established | Axioms Used | Status |
|---|---|---|---|---|
| `confidential_select_le_remaining` | `lean/BlindBountyProof.lean` | `fheSelectPaid cand rem ≤ rem` | none | PROVED |
| `confidential_select_exact_when_fits` | `lean/BlindBountyProof.lean` | `cand ≤ rem → fheSelectPaid cand rem = cand` | none | PROVED |
| `confidential_select_zero_when_over` | `lean/BlindBountyProof.lean` | `rem < cand → fheSelectPaid cand rem = 0` | none | PROVED |
| `no_double_payout` | `lean/BlindBountyProof.lean` | Settled claim always rejects second `settleStep` | `[propext]` | PROVED |
| `settle_prevents_replay` | `lean/BlindBountyProof.lean` | After a successful `settleStep`, replay yields `none` | `[propext]` | PROVED |
| `settle_preserves_budget_conservation` | `lean/BlindBountyProof.lean` | `remaining + settled = initialBudget` invariant preserved | `[propext, Quot.sound]` | PROVED |
| `no_overpay` | `lean/BlindBountyProof.lean` | Valid state implies `settled ≤ initialBudget` | `[propext, Quot.sound]` | PROVED |
| `close_refund_conserves_budget` | `lean/BlindBountyProof.lean` | `refund + settled = initialBudget` on program close | `[propext, Quot.sound]` | PROVED |
| `first_commit_wins` | `lean/BlindBountyProof.lean` | Duplicate `proofHash` is rejected (anti-frontrun) | none | PROVED |
| `commit_binds_proof` | `lean/BlindBountyProof.lean` | Successful `commitStep` binds `proofHash` to earliest claim | none | PROVED |
| `commit_preserves_other_proofs` | `lean/BlindBountyProof.lean` | Distinct proof hashes remain unmodified | none | PROVED |

## Trusted Components & Out-of-Scope Properties
- **Trusted:** Zama FHEVM coprocessor & KMS/relayer (`https://relayer.testnet.zama.org`), OpenZeppelin ERC-7984 `cUSDT` implementation, EVM/Solc 0.8.24 compilation, `keccak256` collision resistance.
- **Not proved in Lean 4:** Side-channel timing/gas leakage outside the pure model, off-chain sponsor judgment honesty, `BlindBountyEscrow.sol` bytecode equivalence to the abstract Lean model, or live BSC Testnet deployment state.
- **Deployment status:** `BlindBountyEscrow.sol` targets `@fhevm/solidity` on BSC Testnet (`chainId: 97`). Local CI tests run against `BlindBountyModel.sol` (plaintext mirror) so contributors can verify invariants without live testnet keys.
