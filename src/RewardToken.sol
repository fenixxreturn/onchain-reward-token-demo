// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable2Step, Ownable} from "@openzeppelin/contracts/access/Ownable2Step.sol";

/// @title RewardToken
/// @notice ERC-20 reward token. Only the owner (intended to be the
///         RewardDistributor) can mint. Ownership changes are two-step
///         to prevent transfers to a wrong or dead address.
contract RewardToken is ERC20, Ownable2Step {
    /// @param initialOwner Address that receives ownership (the minter).
    constructor(address initialOwner)
        ERC20("Reward Token", "RWD")
        Ownable(initialOwner)
    {}

    /// @notice Mint `amount` tokens to `to`. Owner only.
    /// @param to Recipient of the newly minted tokens.
    /// @param amount Amount to mint (18 decimals).
    function mint(address to, uint256 amount) external onlyOwner {
        _mint(to, amount);
    }
}
