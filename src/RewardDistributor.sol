// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Ownable2Step, Ownable} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {RewardToken} from "./RewardToken.sol";

/// @title RewardDistributor
/// @notice Mints reward tokens for completed tasks, exactly once per task.
///         The `rewarded` mapping is the on-chain idempotency guard: even if
///         the off-chain caller retries or races, a task id can never be
///         rewarded twice.
contract RewardDistributor is Ownable2Step {
    /// @notice The reward token this distributor mints. Immutable by design.
    RewardToken public immutable token;

    /// @notice True once a task id has been rewarded.
    mapping(bytes32 taskId => bool) public rewarded;

    /// @notice Emitted when a task is rewarded.
    event Rewarded(bytes32 indexed taskId, address indexed to, uint256 amount);

    /// @notice Task was already rewarded; each task pays out exactly once.
    error AlreadyRewarded(bytes32 taskId);
    /// @notice Recipient is the zero address.
    error ZeroAddress();
    /// @notice Reward amount is zero.
    error ZeroAmount();

    /// @param token_ Reward token; this contract must own it to mint.
    /// @param initialOwner Authorized rewarder.
    constructor(RewardToken token_, address initialOwner) Ownable(initialOwner) {
        token = token_;
    }

    /// @notice Reward a completed task by minting `amount` tokens to `to`.
    /// @dev Effects (mark rewarded) before interaction (mint) — CEI, so even
    ///      a malicious token could not re-enter into a double reward.
    /// @param taskId Unique task identifier (e.g. keccak256 of an off-chain id).
    /// @param to Recipient of the reward.
    /// @param amount Reward amount.
    function reward(bytes32 taskId, address to, uint256 amount) external onlyOwner {
        if (rewarded[taskId]) revert AlreadyRewarded(taskId);
        if (to == address(0)) revert ZeroAddress();
        if (amount == 0) revert ZeroAmount();

        rewarded[taskId] = true;
        token.mint(to, amount);
        emit Rewarded(taskId, to, amount);
    }
}
