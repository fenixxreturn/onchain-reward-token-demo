// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {RewardToken} from "../src/RewardToken.sol";
import {RewardDistributor} from "../src/RewardDistributor.sol";

contract RewardDistributorTest is Test {
    RewardToken token;
    RewardDistributor distributor;

    address rewarder = makeAddr("rewarder");
    address alice = makeAddr("alice");
    address mallory = makeAddr("mallory");

    bytes32 constant TASK_A = keccak256("task-a");
    bytes32 constant TASK_B = keccak256("task-b");

    event Rewarded(bytes32 indexed taskId, address indexed to, uint256 amount);

    function setUp() public {
        // Deploy token owned by this test, then hand ownership (mint rights)
        // to the distributor via the two-step flow.
        token = new RewardToken(address(this));
        distributor = new RewardDistributor(token, rewarder);
        token.transferOwnership(address(distributor));
        vm.prank(address(distributor));
        token.acceptOwnership();
    }

    // --- authorization ---

    function test_reward_revertsForNonOwner() public {
        vm.prank(mallory);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, mallory));
        distributor.reward(TASK_A, alice, 1e18);
    }

    function test_mint_revertsForNonOwner() public {
        vm.prank(mallory);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, mallory));
        token.mint(mallory, 1e18);
    }

    // --- idempotency: the core guarantee ---

    function test_reward_sameTaskTwice_revertsAlreadyRewarded() public {
        vm.prank(rewarder);
        distributor.reward(TASK_A, alice, 1e18);

        vm.prank(rewarder);
        vm.expectRevert(abi.encodeWithSelector(RewardDistributor.AlreadyRewarded.selector, TASK_A));
        distributor.reward(TASK_A, alice, 1e18);

        // Retry with a different recipient/amount is still the same task.
        vm.prank(rewarder);
        vm.expectRevert(abi.encodeWithSelector(RewardDistributor.AlreadyRewarded.selector, TASK_A));
        distributor.reward(TASK_A, mallory, 5e18);

        assertEq(token.balanceOf(alice), 1e18);
        assertEq(token.totalSupply(), 1e18);
    }

    // --- happy path ---

    function test_reward_mintsExactAmountAndEmits() public {
        vm.expectEmit(true, true, false, true, address(distributor));
        emit Rewarded(TASK_A, alice, 42e18);

        vm.prank(rewarder);
        distributor.reward(TASK_A, alice, 42e18);

        assertEq(token.balanceOf(alice), 42e18);
        assertEq(token.totalSupply(), 42e18);
        assertTrue(distributor.rewarded(TASK_A));
        assertFalse(distributor.rewarded(TASK_B));
    }

    // --- input validation ---

    function test_reward_revertsOnZeroAddress() public {
        vm.prank(rewarder);
        vm.expectRevert(RewardDistributor.ZeroAddress.selector);
        distributor.reward(TASK_A, address(0), 1e18);
    }

    function test_reward_revertsOnZeroAmount() public {
        vm.prank(rewarder);
        vm.expectRevert(RewardDistributor.ZeroAmount.selector);
        distributor.reward(TASK_A, alice, 0);
    }

    // --- two-step ownership ---

    function test_ownership_twoStepTransfer() public {
        address newRewarder = makeAddr("newRewarder");

        vm.prank(rewarder);
        distributor.transferOwnership(newRewarder);

        // Pending owner has no power yet.
        assertEq(distributor.owner(), rewarder);
        vm.prank(newRewarder);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, newRewarder));
        distributor.reward(TASK_A, alice, 1e18);

        vm.prank(newRewarder);
        distributor.acceptOwnership();
        assertEq(distributor.owner(), newRewarder);

        // New owner can reward; old owner cannot.
        vm.prank(newRewarder);
        distributor.reward(TASK_A, alice, 1e18);
        vm.prank(rewarder);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, rewarder));
        distributor.reward(TASK_B, alice, 1e18);
    }

    // --- fuzz: supply conservation ---
    // Total supply must equal the sum over UNIQUE task ids of their first
    // rewarded amount; duplicate ids must revert and mint nothing.
    // Mutation-checked: deleting the AlreadyRewarded guard makes this fail.
    function testFuzz_totalSupplyEqualsSumOfUniqueRewards(bytes32[3] memory ids, uint96[3] memory rawAmts) public {
        uint256 expected;
        for (uint256 i = 0; i < 3; i++) {
            uint256 amt = bound(uint256(rawAmts[i]), 1, type(uint96).max);
            bool dup = (i > 0 && ids[i] == ids[0]) || (i > 1 && ids[i] == ids[1]);
            vm.prank(rewarder);
            if (dup) {
                vm.expectRevert(abi.encodeWithSelector(RewardDistributor.AlreadyRewarded.selector, ids[i]));
                distributor.reward(ids[i], alice, amt);
            } else {
                distributor.reward(ids[i], alice, amt);
                expected += amt;
            }
        }
        assertEq(token.totalSupply(), expected);
        assertEq(token.balanceOf(alice), expected);
    }
}
