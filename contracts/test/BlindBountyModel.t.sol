// SPDX-License-Identifier: BSD-3-Clause-Clear
pragma solidity ^0.8.24;

import {BlindBountyModel} from "../src/BlindBountyModel.sol";

interface Vm {
    function warp(uint256) external;
    function prank(address) external;
    function expectRevert(bytes4) external;
    function expectRevert(bytes calldata) external;
}

contract BlindBountyModelTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    BlindBountyModel escrow;
    address constant SPONSOR = address(0xA11CE);
    address constant ALICE = address(0xB0B1);
    address constant COPYCAT = address(0xBAD);

    function setUp() public {
        escrow = new BlindBountyModel();
        vm.warp(1_000_000);
    }

    function test_FullLifecycleConservesBudget() public {
        vm.prank(SPONSOR);
        uint256 pid = escrow.createProgram(keccak256("scope-v1"), 2_000_000, 10_000);

        vm.prank(ALICE);
        uint256 cid = escrow.commitClaim(pid, keccak256("lean-proof-1"), 4_000);

        vm.prank(SPONSOR);
        uint64 paid = escrow.settleClaim(cid, 3_500);
        require(paid == 3_500, "wrong paid");

        (, , uint64 initB, uint64 remB, uint64 setB, , ) = escrow.programs(pid);
        require(remB == 6_500 && setB == 3_500 && remB + setB == initB, "budget conservation failed");

        vm.prank(SPONSOR);
        uint64 refund = escrow.closeProgram(pid);
        require(refund == 6_500, "wrong refund");
    }

    function test_BranchlessOverBudgetPaysZero() public {
        vm.prank(SPONSOR);
        uint256 pid = escrow.createProgram(keccak256("scope-v2"), 2_000_000, 1_000);

        vm.prank(ALICE);
        uint256 cid = escrow.commitClaim(pid, keccak256("poc-1"), 5_000);

        vm.prank(SPONSOR);
        uint64 paid = escrow.settleClaim(cid, 5_000);
        require(paid == 0, "over-budget must pay 0 without leaking/reverting");

        (, , , uint64 remB, uint64 setB, , ) = escrow.programs(pid);
        require(remB == 1_000 && setB == 0, "remaining must stay intact");
    }

    function test_FirstCommitWinsBlocksFrontrunner() public {
        vm.prank(SPONSOR);
        uint256 pid = escrow.createProgram(keccak256("scope-v3"), 2_000_000, 10_000);
        bytes32 proof = keccak256("unique-poc");

        vm.prank(ALICE);
        escrow.commitClaim(pid, proof, 2_000);

        vm.prank(COPYCAT);
        vm.expectRevert(abi.encodeWithSelector(BlindBountyModel.ProofAlreadyCommittedEarlier.selector, uint256(1)));
        escrow.commitClaim(pid, proof, 2_000);
    }

    function test_NoDoublePayout() public {
        vm.prank(SPONSOR);
        uint256 pid = escrow.createProgram(keccak256("scope-v4"), 2_000_000, 10_000);

        vm.prank(ALICE);
        uint256 cid = escrow.commitClaim(pid, keccak256("poc-double"), 1_000);

        vm.prank(SPONSOR);
        escrow.settleClaim(cid, 1_000);

        vm.prank(SPONSOR);
        vm.expectRevert(BlindBountyModel.ClaimAlreadySettled.selector);
        escrow.settleClaim(cid, 1_000);
    }

    function test_OnlySponsorCanSettle() public {
        vm.prank(SPONSOR);
        uint256 pid = escrow.createProgram(keccak256("scope-v5"), 2_000_000, 10_000);

        vm.prank(ALICE);
        uint256 cid = escrow.commitClaim(pid, keccak256("poc-auth"), 1_000);

        vm.prank(ALICE);
        vm.expectRevert(BlindBountyModel.NotSponsor.selector);
        escrow.settleClaim(cid, 1_000);
    }

    function testFuzz_BudgetAlwaysConserved(uint64 budget, uint64 c1, uint64 c2) public {
        vm.prank(SPONSOR);
        uint256 pid = escrow.createProgram(keccak256("fuzz"), 2_000_000, budget);

        vm.prank(ALICE);
        uint256 id1 = escrow.commitClaim(pid, keccak256("p1"), c1);
        vm.prank(ALICE);
        uint256 id2 = escrow.commitClaim(pid, keccak256("p2"), c2);

        vm.prank(SPONSOR);
        escrow.settleClaim(id1, c1);
        vm.prank(SPONSOR);
        escrow.settleClaim(id2, c2);

        (, , uint64 initB, uint64 remB, uint64 setB, , ) = escrow.programs(pid);
        require(uint256(remB) + uint256(setB) == uint256(initB), "conservation broken");
        require(setB <= initB, "overpay");
    }

    function test_CannotCommitAfterDeadline() public {
        vm.prank(SPONSOR);
        uint256 pid = escrow.createProgram(keccak256("scope-exp"), 1_500_000, 10_000);
        vm.warp(1_500_001);

        vm.prank(ALICE);
        vm.expectRevert(BlindBountyModel.ProgramExpired.selector);
        escrow.commitClaim(pid, keccak256("late-proof"), 1_000);
    }

    function test_ZeroHashReverts() public {
        vm.prank(SPONSOR);
        vm.expectRevert(BlindBountyModel.ZeroHash.selector);
        escrow.createProgram(bytes32(0), 2_000_000, 10_000);

        vm.prank(SPONSOR);
        uint256 pid = escrow.createProgram(keccak256("scope-ok"), 2_000_000, 10_000);

        vm.prank(ALICE);
        vm.expectRevert(BlindBountyModel.ZeroHash.selector);
        escrow.commitClaim(pid, bytes32(0), 1_000);
    }

    function testFuzz_NoFrontrunAndExactRefund(uint64 budget, uint64 req) public {
        vm.prank(SPONSOR);
        uint256 pid = escrow.createProgram(keccak256("fuzz-refund"), 2_000_000, budget);
        bytes32 pHash = keccak256(abi.encodePacked("proof", budget, req));

        vm.prank(ALICE);
        uint256 cid = escrow.commitClaim(pid, pHash, req);

        vm.prank(COPYCAT);
        vm.expectRevert(abi.encodeWithSelector(BlindBountyModel.ProofAlreadyCommittedEarlier.selector, cid));
        escrow.commitClaim(pid, pHash, req);

        vm.prank(SPONSOR);
        uint64 paid = escrow.settleClaim(cid, req);
        vm.prank(SPONSOR);
        uint64 refund = escrow.closeProgram(pid);
        require(uint256(paid) + uint256(refund) == uint256(budget), "exact refund mismatch");
    }
}
