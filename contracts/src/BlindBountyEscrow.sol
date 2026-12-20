// SPDX-License-Identifier: BSD-3-Clause-Clear
pragma solidity ^0.8.24;

import {FHE, euint64, ebool, externalEuint64} from "@fhevm/solidity/lib/FHE.sol";
import {ZamaMultiChainConfig} from "@fhevm/solidity/config/ZamaConfig.sol";

/// @notice Minimal ERC-7984 confidential token interface used for cUSDT settlement on BSC Testnet.
interface IERC7984Minimal {
    function confidentialTransferFrom(address from, address to, euint64 amount) external returns (euint64);
    function confidentialTransfer(address to, euint64 amount) external returns (euint64);
}

/// @title BlindBountyEscrow
/// @notice Confidential bug-bounty & formal-proof escrow powered by Zama FHEVM on BSC Testnet (chainId 97).
/// @dev Solves two real researcher pain points:
///   1. First-commit anti-frontrun ordering: proofHash commitments are timestamped on-chain before reveal.
///   2. Confidentiality of payout, remaining bounty budget, and rejected report severities via FHE (euint64).
contract BlindBountyEscrow is ZamaMultiChainConfig {
    enum ProgramStatus {
        Active,
        Closed
    }

    struct Program {
        address sponsor;
        bytes32 scopeHash; // Hash of program brief / target commit hash
        euint64 remainingBudget; // Encrypted cUSDT budget remaining
        euint64 totalSettled; // Encrypted cumulative cUSDT paid out
        uint64 deadline;
        ProgramStatus status;
    }

    struct Claim {
        uint256 programId;
        address researcher;
        bytes32 proofHash; // Commitment hash of PoC or Lean 4 Proof.lean
        euint64 requestedAmount; // Encrypted claimed reward (hidden from competitors)
        euint64 approvedAmount; // Encrypted amount actually settled (0 if rejected or over budget)
        uint64 committedAt; // On-chain anti-frontrun timestamp
        bool settled;
    }

    IERC7984Minimal public immutable token;
    uint256 public nextProgramId = 1;
    uint256 public nextClaimId = 1;

    mapping(uint256 => Program) public programs;
    mapping(uint256 => Claim) public claims;
    /// @notice Tracks the earliest claim ID that committed a given (programId, proofHash) pair.
    mapping(uint256 => mapping(bytes32 => uint256)) public earliestClaimByProof;

    event ProgramCreated(uint256 indexed programId, address indexed sponsor, bytes32 scopeHash, uint64 deadline);
    event ClaimCommitted(uint256 indexed programId, uint256 indexed claimId, address indexed researcher, bytes32 proofHash, uint64 committedAt);
    event ClaimSettled(uint256 indexed programId, uint256 indexed claimId, address indexed researcher);
    event ProgramClosed(uint256 indexed programId);

    error NotSponsor();
    error ProgramNotActive();
    error ProgramExpired();
    error ClaimAlreadySettled();
    error ClaimNotFound();
    error ProofAlreadyCommittedEarlier(uint256 existingClaimId);
    error InvalidDeadline();
    error ZeroHash();

    constructor(address confidentialToken) {
        token = IERC7984Minimal(confidentialToken);
    }

    /// @notice Creates a bounty program funded with an FHE-encrypted cUSDT budget.
    function createProgram(
        bytes32 scopeHash,
        uint64 deadline,
        externalEuint64 encryptedBudget,
        bytes calldata inputProof
    ) external returns (uint256 programId) {
        if (scopeHash == bytes32(0)) revert ZeroHash();
        if (deadline <= block.timestamp) revert InvalidDeadline();

        euint64 budget = FHE.fromExternal(encryptedBudget, inputProof);
        FHE.allowThis(budget);
        FHE.allow(budget, msg.sender);

        // Transfer encrypted budget into escrow (caller must authorize this contract as ERC-7984 operator).
        token.confidentialTransferFrom(msg.sender, address(this), budget);

        euint64 zero = FHE.asEuint64(0);
        FHE.allowThis(zero);
        FHE.allow(zero, msg.sender);

        programId = nextProgramId++;
        programs[programId] = Program({
            sponsor: msg.sender,
            scopeHash: scopeHash,
            remainingBudget: budget,
            totalSettled: zero,
            deadline: deadline,
            status: ProgramStatus.Active
        });

        emit ProgramCreated(programId, msg.sender, scopeHash, deadline);
    }

    /// @notice Commits a proof hash + encrypted payout request before public disclosure.
    /// @dev Enforces first-commit wins per (programId, proofHash) to prevent front-running / plagiarism.
    function commitClaim(
        uint256 programId,
        bytes32 proofHash,
        externalEuint64 encryptedRequest,
        bytes calldata inputProof
    ) external returns (uint256 claimId) {
        Program storage p = programs[programId];
        if (p.sponsor == address(0) || p.status != ProgramStatus.Active) revert ProgramNotActive();
        if (block.timestamp > p.deadline) revert ProgramExpired();
        if (proofHash == bytes32(0)) revert ZeroHash();

        uint256 prior = earliestClaimByProof[programId][proofHash];
        if (prior != 0) revert ProofAlreadyCommittedEarlier(prior);

        euint64 req = FHE.fromExternal(encryptedRequest, inputProof);
        FHE.allowThis(req);
        FHE.allow(req, msg.sender);
        FHE.allow(req, p.sponsor);

        euint64 zero = FHE.asEuint64(0);
        FHE.allowThis(zero);

        claimId = nextClaimId++;
        earliestClaimByProof[programId][proofHash] = claimId;

        claims[claimId] = Claim({
            programId: programId,
            researcher: msg.sender,
            proofHash: proofHash,
            requestedAmount: req,
            approvedAmount: zero,
            committedAt: uint64(block.timestamp),
            settled: false
        });

        emit ClaimCommitted(programId, claimId, msg.sender, proofHash, uint64(block.timestamp));
    }

    /// @notice Settles a claim confidentially using branchless FHE budget selection.
    /// @dev Computes `canPay = (approved <= remainingBudget)` and `paid = canPay ? approved : 0`
    ///      completely under FHE, so neither the payout nor the remaining budget is leaked on-chain.
    ///      Formal invariants proved in lean/BlindBountyProof.lean.
    function settleClaim(
        uint256 claimId,
        externalEuint64 encryptedApproved,
        bytes calldata inputProof
    ) external {
        Claim storage c = claims[claimId];
        if (c.researcher == address(0)) revert ClaimNotFound();
        if (c.settled) revert ClaimAlreadySettled();

        Program storage p = programs[c.programId];
        if (msg.sender != p.sponsor) revert NotSponsor();
        if (p.status != ProgramStatus.Active) revert ProgramNotActive();

        // Mark settled BEFORE external token call (checks-effects-interactions).
        c.settled = true;

        euint64 candidate = FHE.fromExternal(encryptedApproved, inputProof);
        ebool fits = FHE.le(candidate, p.remainingBudget);
        euint64 paid = FHE.select(fits, candidate, FHE.asEuint64(0));

        p.remainingBudget = FHE.sub(p.remainingBudget, paid);
        p.totalSettled = FHE.add(p.totalSettled, paid);
        c.approvedAmount = paid;

        FHE.allowThis(p.remainingBudget);
        FHE.allow(p.remainingBudget, p.sponsor);
        FHE.allowThis(p.totalSettled);
        FHE.allow(p.totalSettled, p.sponsor);
        FHE.allowThis(c.approvedAmount);
        FHE.allow(c.approvedAmount, p.sponsor);
        FHE.allow(c.approvedAmount, c.researcher);

        token.confidentialTransfer(c.researcher, paid);

        emit ClaimSettled(c.programId, claimId, c.researcher);
    }

    /// @notice Closes a program and returns the encrypted remaining budget to the sponsor.
    function closeProgram(uint256 programId) external {
        Program storage p = programs[programId];
        if (msg.sender != p.sponsor) revert NotSponsor();
        if (p.status != ProgramStatus.Active) revert ProgramNotActive();

        p.status = ProgramStatus.Closed;
        euint64 refund = p.remainingBudget;
        euint64 zero = FHE.asEuint64(0);
        p.remainingBudget = zero;

        FHE.allowThis(p.remainingBudget);
        FHE.allow(p.remainingBudget, p.sponsor);
        FHE.allow(refund, p.sponsor);

        token.confidentialTransfer(p.sponsor, refund);
        emit ProgramClosed(programId);
    }

    /// @notice Returns encrypted handles for authorized off-chain EIP-712 decryption via Zama Relayer.
    function getProgramHandles(uint256 programId) external view returns (euint64 remaining, euint64 settled) {
        Program storage p = programs[programId];
        return (p.remainingBudget, p.totalSettled);
    }

    function getClaimHandles(uint256 claimId) external view returns (euint64 requested, euint64 approved) {
        Claim storage c = claims[claimId];
        return (c.requestedAmount, c.approvedAmount);
    }
}
