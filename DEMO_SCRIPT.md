# BlindBounty — Demo Video Script & X Post Draft

**Track:** BNB Chain Privacy Hackathon — **Zama Track** (BSC Testnet, `chainId: 97`, ERC-7984 `cUSDT`)  
**Target length:** 2:30 – 3:00 min  
**Repo:** `https://github.com/deliremzi80/blind-bounty`

---

## Pre-Recording Setup
```bash
# Terminal 1 — Start local simulator cockpit
node web/server.mjs
# Open http://127.0.0.1:4181

# Terminal 2 — Have verification commands ready
lean lean/BlindBountyProof.lean
cd contracts && forge test -vv
```

*(Note for honesty: Clearly state that the web cockpit simulates the Zama FHEVM handles locally and the Foundry suite tests `BlindBountyModel.sol`, while `BlindBountyEscrow.sol` is the full `@fhevm/solidity` + ERC-7984 contract targeting BSC Testnet `chainId: 97`.)*

---

## Scene-by-Scene Script

### 0:00 – 0:25 | Hook — The Real Problem
- **Screen:** `BlindBounty` cockpit (`http://127.0.0.1:4181`) or GitHub README.
- **Voiceover (EN):**
  > "Public bug bounties and formal-verification races leak two things that hurt researchers and protocols: first, early PoCs and proofs get front-run or copied before payout lands; second, remaining bounty pools and payout amounts leak on-chain. **BlindBounty** solves both using Zama FHEVM on BSC Testnet and formally verified Lean 4 invariants."
- **Seslendirme (TR):**
  > "Açık bug bounty ve formal verification yarışlarında iki kritik sızıntı var: araştırmacının PoC veya kanıtı erken gönderildiğinde kopyalanıp front-run edilebiliyor; ayrıca kalan ödül havuzu ve ödemeler zincirde herkese açılıyor. **BlindBounty**, Zama FHEVM (BSC Testnet) ve Lean 4 matematiksel kanıtlarıyla ikisini de çözüyor."

### 0:25 – 0:55 | Step 1 — Create FHE-Encrypted Program
- **Action:** Keep **Sponsor View** LOCKED (`enc_0x...`). Click **`Create Encrypted Program`** (`budget = 10000`).
- **Point out:** Top cards show `enc_0x...` ciphertext handles for **Initial Budget**, **Remaining Handle**, and **Total Settled Handle** — observers see zero plaintext amounts.
- **Voiceover (EN):**
  > "A sponsor funds a bounty program with an encrypted `euint64` cUSDT budget using ERC-7984. On-chain observers only ever see ciphertext handles — never the remaining treasury."

### 0:55 – 1:35 | Step 2 — Commit Proof + Block a Frontrunner
- **Action:**
  1. Click **`Commit Encrypted Claim`** (`reqAmt = 4000`). Point to `ClaimCommitted #1` in the Event Log.
  2. Click **`Simulate Frontrunner Copy`**.
  3. Point to the red revert in the Event Log: `REVERT ProofAlreadyCommittedEarlier(1) — frontrunner blocked!`
- **Voiceover (EN):**
  > "The researcher commits the SHA-256 hash of their PoC or Lean 4 proof alongside an encrypted payout request. When a copycat tries to resubmit the exact same proof hash, the contract enforces first-commit-wins and reverts with `ProofAlreadyCommittedEarlier(1)`."

### 1:35 – 2:10 | Step 3 — Branchless FHE Settlement & Authorized View
- **Action:**
  1. Click **`Settle (FHE)`** on Claim `#1`.
  2. Commit a second claim with `reqAmt = 99999` (over budget!) and click **`Settle (FHE)`**. Point out: **zero revert, zero leak** — branchless `FHE.select(cand <= rem, cand, 0)` pays `0`!
  3. Click **`Toggle Sponsor View (EIP-712)`** to reveal plaintext (`10,000 cUSDT`, `6,000 cUSDT` remaining, `4,000 cUSDT` settled, Claim `#2` paid `0`), showing `Conservation Invariant: VERIFIED`.
- **Voiceover (EN):**
  > "Settlement is completely branchless under FHE: `FHE.select(candidate <= remainingBudget, candidate, 0)`. Even an over-budget claim settles without reverting or leaking how much pool is left. Only authorized EIP-712 decryption reveals the plaintext balances."

### 2:10 – 2:45 | Step 4 — Lean 4.36.0 Proof + Foundry Fuzz Verification
- **Action:** Switch to Terminal 2 and run:
  - `lean lean/BlindBountyProof.lean` (zero errors, zero `sorry`, zero custom axioms)
  - `cd contracts && forge test -vv` (`6/6 passed`, `256 fuzz runs`)
- **Point out:** Show `PROOF_COVERAGE.md` table (`no_double_payout`, `settle_prevents_replay`, `settle_preserves_budget_conservation`, `no_overpay`, `first_commit_wins`, `confidential_select_le_remaining`).
- **Voiceover (EN):**
  > "Unlike standard hackathon escrows, our state machine is formally verified in Lean 4.36.0 with zero `sorry` and zero custom axioms, paired with Foundry unit and 256-run fuzz tests."

### 2:45 – 3:00 | Wrap-Up
- **Screen:** Show GitHub repo URL + `PROOF_COVERAGE.md`.
- **Voiceover (EN):**
  > "That's BlindBounty — confidential FHE escrow on BSC Testnet, first-commit anti-frontrun ordering, and machine-checked Lean 4 guarantees. Check out the repo on GitHub."

---

## Draft X (Twitter) Post (HackQuest Deliverable)
> Built **BlindBounty** for the @BNBCHAIN Privacy Hackathon (@zama track): a confidential bug-bounty & Lean 4 proof escrow on BSC Testnet (ERC-7984 `cUSDT`).
>
> - First-commit `proofHash` ordering blocks frontrunners
> - Branchless `FHE.select` keeps payouts & remaining pools private
> - 11 Lean 4.36.0 theorems (0 `sorry`, 0 custom axioms) + 6/6 Foundry tests (256 fuzz runs)
>
> Repo: https://github.com/deliremzi80/blind-bounty
