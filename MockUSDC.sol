// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/// @notice Demo stablecoin for Fuji testnet only. Anyone can call faucet().
contract MockUSDC is ERC20 {
    constructor() ERC20("Mock USD Coin", "mUSDC") {}

    function decimals() public pure override returns (uint8) { return 6; }

    function faucet() external { _mint(msg.sender, 1_000 * 10 ** 6); }
}
