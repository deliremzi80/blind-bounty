// SPDX-License-Identifier: BSD-3-Clause-Clear
pragma solidity ^0.8.24;

/// @title LocalFHEMock & Foundry Executable Harness
/// @notice Faithful plaintext simulation of BlindBountyEscrow's exact state transitions and
///         branchless `select(c <= rem, c, 0)` logic for deterministic Foundry unit + invariant testing.
/// @dev Clearly separated from the real `@fhevm/solidity` contract in `src/BlindBountyEscrow.sol`
///      which targets Zama's BSC Testnet FHE coprocessor (chainId 97).
contract BlindBountyModel {
    enum ProgramStatus { Active, Closed }

    struct Program {
        address sponsor;
        bytes32 scopeHash;
        uint64 initialBudget;
        uint64 remainingBudget;
        uint64 totalSettled;
        uint64 deadline;
        ProgramStatus status;
    }

    struct Claim {
        uint256 programId;
        address researcher;
        bytes32 proofHash;
        uint64 requestedAmount;
        uint64 approvedAmount;
        uint64 committedAt;
        bool settled;
    }

    uint256 public nextProgramId = 1;
    uint256 public nextClaimId = 1;
    mapping(uint256 => Program) public programs;
    mapping(uint256 => Claim) public claims;
    mapping(uint256 => mapping(bytes32 => uint256)) public earliestClaimByProof;

    error NotSponsor();
    error ProgramNotActive();
    error ProgramExpired();
    error ClaimAlreadySettled();
    error ClaimNotFound();
    error ProofAlreadyCommittedEarlier(uint256 existingClaimId);
    error InvalidDeadline();
    error ZeroHash();

    function createProgram(bytes32 scopeHash, uint64 deadline, uint64 budget) external returns (uint256 programId) {
        if (scopeHash == bytes32(0)) revert ZeroHash();
        if (deadline <= block.timestamp) revert InvalidDeadline();
        programId = nextProgramId++;
        programs[programId] = Program({
            sponsor: msg.sender,
            scopeHash: scopeHash,
            initialBudget: budget,
            remainingBudget: budget,
            totalSettled: 0,
            deadline: deadline,
            status: ProgramStatus.Active
        });
    }

    function commitClaim(uint256 programId, bytes32 proofHash, uint64 requested) external returns (uint256 claimId) {
        Program storage p = programs[programId];
        if (p.sponsor == address(0) || p.status != ProgramStatus.Active) revert ProgramNotActive();
        if (block.timestamp > p.deadline) revert ProgramExpired();
        if (proofHash == bytes32(0)) revert ZeroHash();

        uint256 prior = earliestClaimByProof[programId][proofHash];
        if (prior != 0) revert ProofAlreadyCommittedEarlier(prior);

        claimId = nextClaimId++;
        earliestClaimByProof[programId][proofHash] = claimId;
        claims[claimId] = Claim({
            programId: programId,
            researcher: msg.sender,
            proofHash: proofHash,
            requestedAmount: requested,
            approvedAmount: 0,
            committedAt: uint64(block.timestamp),
            settled: false
        });
    }

    function settleClaim(uint256 claimId, uint64 candidate) external returns (uint64 paid) {
        Claim storage c = claims[claimId];
        if (c.researcher == address(0)) revert ClaimNotFound();
        if (c.settled) revert ClaimAlreadySettled();
        Program storage p = programs[c.programId];
        if (msg.sender != p.sponsor) revert NotSponsor();
        if (p.status != ProgramStatus.Active) revert ProgramNotActive();

        c.settled = true;
        // Mirrors FHE.select(FHE.le(candidate, p.remainingBudget), candidate, 0)
        paid = candidate <= p.remainingBudget ? candidate : 0;
        p.remainingBudget -= paid;
        p.totalSettled += paid;
        c.approvedAmount = paid;
    }

    function closeProgram(uint256 programId) external returns (uint64 refund) {
        Program storage p = programs[programId];
        if (msg.sender != p.sponsor) revert NotSponsor();
        if (p.status != ProgramStatus.Active) revert ProgramNotActive();
        p.status = ProgramStatus.Closed;
        refund = p.remainingBudget;
        p.remainingBudget = 0;
    }
}
