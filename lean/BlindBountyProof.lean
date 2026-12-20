-- BlindBounty Escrow Formal Verification Spec (Lean 4, zero dependencies)
-- Verifies the core mathematical invariants of BlindBountyEscrow.sol:
--   1. budget_conservation: remaining + settled = initialBudget
--   2. no_overpay: settled <= initialBudget
--   3. no_double_payout: a settled claim can never transition to settled again
--   4. first_commit_wins: duplicate proofHash cannot overwrite an earlier claim
--   5. confidential_select_bounds: branchless FHE select(c <= rem, c, 0) <= rem

namespace BlindBounty

/-- Pure model of a bounty program escrow state matching BlindBountyEscrow.sol. -/
structure ProgramState where
  initialBudget : Nat
  remaining     : Nat
  settled       : Nat
  deriving Repr, DecidableEq

/-- Well-formedness invariant: conservation of funds and no underflow. -/
def ProgramState.Valid (s : ProgramState) : Prop :=
  s.remaining + s.settled = s.initialBudget

/-- Pure model of a researcher claim. -/
structure Claim where
  claimId     : Nat
  proofHash   : Nat
  committedAt : Nat
  isSettled   : Bool
  paid        : Nat
  deriving Repr, DecidableEq

/-- Branchless FHE settlement function: `paid = if candidate <= remaining then candidate else 0`. -/
def fheSelectPaid (candidate remaining : Nat) : Nat :=
  if candidate <= remaining then candidate else 0

/-- State transition for `settleClaim` (checks-effects-interactions). -/
def settleStep (s : ProgramState) (c : Claim) (candidate : Nat) : Option (ProgramState × Claim) :=
  if c.isSettled then
    none
  else
    let paid := fheSelectPaid candidate s.remaining
    let s' : ProgramState := {
      initialBudget := s.initialBudget
      remaining     := s.remaining - paid
      settled       := s.settled + paid
    }
    let c' : Claim := {
      claimId     := c.claimId
      proofHash   := c.proofHash
      committedAt := c.committedAt
      isSettled   := true
      paid        := paid
    }
    some (s', c')

/-- State transition for `closeProgram`. -/
def closeStep (s : ProgramState) : ProgramState × Nat :=
  let refund := s.remaining
  ({ initialBudget := s.initialBudget, remaining := 0, settled := s.settled }, refund)

/-- Registry mapping proofHash -> optional earliest Claim. -/
def ProofRegistry := Nat → Option Claim

/-- State transition for `commitClaim` enforcing first-commit-wins uniqueness. -/
def commitStep (reg : ProofRegistry) (c : Claim) : Option ProofRegistry :=
  match reg c.proofHash with
  | some _ => none
  | none   => some (fun h => if h = c.proofHash then some c else reg h)

-- ============================================================================
-- Theorems
-- ============================================================================

/-- Branchless FHE select never exceeds the available encrypted remaining budget. -/
theorem confidential_select_le_remaining (candidate remaining : Nat) :
    fheSelectPaid candidate remaining ≤ remaining := by
  unfold fheSelectPaid
  split
  · assumption
  · exact Nat.zero_le remaining

/-- Branchless FHE select returns `candidate` exactly when it fits in `remaining`. -/
theorem confidential_select_exact_when_fits (candidate remaining : Nat)
    (h : candidate ≤ remaining) :
    fheSelectPaid candidate remaining = candidate := by
  unfold fheSelectPaid
  simp [h]

/-- Branchless FHE select returns `0` when `candidate` exceeds `remaining` (no leak / no revert). -/
theorem confidential_select_zero_when_over (candidate remaining : Nat)
    (h : remaining < candidate) :
    fheSelectPaid candidate remaining = 0 := by
  unfold fheSelectPaid
  have hnot : ¬ (candidate ≤ remaining) := Nat.not_le_of_gt h
  simp [hnot]

/-- A settled claim can never be settled a second time (no double payout). -/
theorem no_double_payout (s : ProgramState) (c : Claim) (candidate : Nat)
    (h : c.isSettled = true) :
    settleStep s c candidate = none := by
  unfold settleStep
  simp [h]

/-- Once `settleStep` succeeds, the resulting claim is marked settled, blocking replay. -/
theorem settle_prevents_replay (s s' : ProgramState) (c c' : Claim) (cand1 cand2 : Nat)
    (h : settleStep s c cand1 = some (s', c')) :
    settleStep s' c' cand2 = none := by
  unfold settleStep at h
  by_cases hs : c.isSettled = true
  · simp [hs] at h
  · simp [hs] at h
    rcases h with ⟨_, hc'⟩
    subst hc'
    unfold settleStep
    simp

/-- `settleStep` strictly preserves budget conservation: `remaining + settled = initialBudget`. -/
theorem settle_preserves_budget_conservation
    (s s' : ProgramState) (c c' : Claim) (candidate : Nat)
    (hvalid : s.Valid)
    (hstep : settleStep s c candidate = some (s', c')) :
    s'.Valid := by
  unfold settleStep at hstep
  by_cases hs : c.isSettled = true
  · simp [hs] at hstep
  · simp [hs] at hstep
    rcases hstep with ⟨hs', _⟩
    subst hs'
    unfold ProgramState.Valid at hvalid ⊢
    dsimp only
    have hle : fheSelectPaid candidate s.remaining ≤ s.remaining :=
      confidential_select_le_remaining candidate s.remaining
    omega

/-- Any valid escrow state never pays out more than its initial budget. -/
theorem no_overpay (s : ProgramState) (hvalid : s.Valid) :
    s.settled ≤ s.initialBudget := by
  unfold ProgramState.Valid at hvalid
  omega

/-- `closeStep` refunds exactly `remaining`, so `refund + settled = initialBudget`. -/
theorem close_refund_conserves_budget (s : ProgramState) (hvalid : s.Valid) :
    (closeStep s).2 + (closeStep s).1.settled = s.initialBudget := by
  unfold closeStep ProgramState.Valid at *
  exact hvalid

/-- `commitStep` rejects any duplicate `proofHash`, preserving the earliest claim (anti-frontrun). -/
theorem first_commit_wins (reg : ProofRegistry) (c1 c2 : Claim)
    (hreg : reg c1.proofHash = some c1)
    (hsame : c2.proofHash = c1.proofHash) :
    commitStep reg c2 = none := by
  unfold commitStep
  rw [hsame, hreg]

/-- After a successful `commitStep`, the registry binds `c.proofHash` to `some c`. -/
theorem commit_binds_proof (reg reg' : ProofRegistry) (c : Claim)
    (h : commitStep reg c = some reg') :
    reg' c.proofHash = some c := by
  unfold commitStep at h
  split at h
  · contradiction
  · injection h with hreg'
    subst hreg'
    simp

/-- A successful `commitStep` leaves all other proof hashes untouched. -/
theorem commit_preserves_other_proofs (reg reg' : ProofRegistry) (c : Claim) (other : Nat)
    (hne : other ≠ c.proofHash)
    (h : commitStep reg c = some reg') :
    reg' other = reg other := by
  unfold commitStep at h
  split at h
  · contradiction
  · injection h with hreg'
    subst hreg'
    simp [hne]

end BlindBounty
