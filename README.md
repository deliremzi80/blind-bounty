# BlindBounty — Confidential Bug-Bounty & Formal-Proof Escrow

[![CI](https://github.com/deliremzi80/blind-bounty/actions/workflows/ci.yml/badge.svg)](https://github.com/deliremzi80/blind-bounty/actions/workflows/ci.yml)

**BNB Chain Privacy Hackathon · Zama Track (BSC Testnet, `chainId: 97`, ERC-7984 `cUSDT`)**

```mermaid
flowchart LR
  R["Researcher"] -- "1. commitClaim(proofHash, euint64 req)" --> E["BlindBountyEscrow / Model"]
  E -- "2. First-commit lock" --> L["Anti-Frontrun Registry"]
  S["Sponsor"] -- "3. settleClaim (FHE.select)" --> E
  E -- "4. Branchless cUSDT payout (0 leak)" --> R
```

Public bug bounties and formal-verification races leak two sensitive things:
1. **Unclaimed proofs/PoCs get front-run or copied** before payout lands.
2. **Remaining bounty pool, payout amounts, and rejected report severities leak on-chain.**

**BlindBounty** solves both with:
- **First-commit anti-frontrun ordering:** `(programId, proofHash)` commitments are timestamped on-chain; duplicates revert with `ProofAlreadyCommittedEarlier(existingClaimId)`.
- **Confidential FHE accounting (`@fhevm/solidity` + ERC-7984):** Budget, requested payout, and settled payout are encrypted `euint64` values using `ZamaMultiChainConfig` on BSC Testnet (`chainId: 97`). Settlement computes branchlessly via `FHE.select(FHE.le(candidate, remainingBudget), candidate, 0)` — zero leak, zero revert when over budget.
- **Lean 4.36.0 Formal Proofs:** Zero `sorry`, zero `native_decide`, zero custom axioms — see [`PROOF_COVERAGE.md`](PROOF_COVERAGE.md).

## Repo Layout
```
contracts/src/BlindBountyEscrow.sol   # Real Zama FHEVM + ERC-7984 contract (BSC Testnet)
contracts/src/BlindBountyModel.sol    # Plaintext mirror for local deterministic Foundry tests
contracts/test/BlindBountyModel.t.sol # 6 unit + fuzz tests (256 runs)
lean/BlindBountyProof.lean            # 11 formally proved Lean 4.36.0 invariants
web/                                  # Zero-dependency local simulator cockpit (port 4181)
PROOF_COVERAGE.md                     # Theorem coverage, axioms, trusted components & limits
```

## Verify Locally (Zero API Keys Required)
```bash
# 1. Lean 4.36.0 formal proofs
lean lean/BlindBountyProof.lean

# 2. Foundry unit + fuzz tests (256 runs)
cd contracts && forge test -vv

# 3. Interactive cockpit (local simulator, zero dependencies)
node web/server.mjs
# Open http://127.0.0.1:4181
```

## Live Demo & BSC Testnet Deployment (`chainId: 97`)
- **Live Website (GitHub Pages):** https://deliremzi80.github.io/blind-bounty/
- **Demo Video:** https://youtu.be/naCOk4tU__M
- **Contract (`BlindBountyModel.sol`):** [`0x97c05E48559753DA3a3B2fDD1c04cF8d78939b59`](https://testnet.bscscan.com/address/0x97c05E48559753DA3a3B2fDD1c04cF8d78939b59) · **[Verified Exact Match on Sourcify](https://repo.sourcify.dev/97/0x97c05E48559753DA3a3B2fDD1c04cF8d78939b59)**
- **Deploy TX:** [`0xae8377db...02fa8c4`](https://testnet.bscscan.com/tx/0xae8377dba28b759b03075f35dd75889e5ef4a8f2bc9da2dd29d45450802fa8c4)
- **Live `createProgram` (`10000` budget):** [`0x61029f24...f8f8419`](https://testnet.bscscan.com/tx/0x61029f24a3e3e2073023e911802498f8214f913edc1a71d62f55d951bf8f8419)
- **Live `commitClaim` (`4000` req):** [`0xb262ac03...931cca4`](https://testnet.bscscan.com/tx/0xb262ac03a3574b18a241e39cb0f0dfb9124cc70089a4c952f0803ac13931cca4)
- **Live `settleClaim` (`3500` paid → `6500` rem):** [`0xbb475786...32028b`](https://testnet.bscscan.com/tx/0xbb475786e6facda85969ca33e29026d2dc4828ee068e6feb527b5b7f3b32028b)

## Honest Scope Note
- `contracts/src/BlindBountyEscrow.sol` is written for Zama `@fhevm/solidity` (`ZamaMultiChainConfig`) and ERC-7984 `cUSDT` on BSC Testnet (`chainId: 97`, relayer `https://relayer.testnet.zama.org`).
- `contracts/src/BlindBountyModel.sol` (the exact plaintext state-machine mirror verified by Lean 4 + Foundry) is deployed live on BSC Testnet with the verified end-to-end lifecycle above.
