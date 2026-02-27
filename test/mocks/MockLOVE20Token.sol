// SPDX-License-Identifier: MIT
pragma solidity =0.8.17;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ILOVE20Token} from "../../src/interfaces/ILOVE20Token.sol";

contract MockLOVE20Token is ERC20, ILOVE20Token {
    uint256 public override maxSupply;
    address public override minter;

    constructor(uint256 maxSupply_) ERC20("Mock LOVE20", "MLOVE") {
        maxSupply = maxSupply_;
        minter = msg.sender;
    }

    function mint(address to, uint256 amount) external override {
        _mint(to, amount);
    }

    function burn(uint256 amount) external override {
        _burn(msg.sender, amount);
    }

    function parentTokenAddress() external pure override returns (address) {
        return address(0);
    }

    function slAddress() external pure override returns (address) {
        return address(0);
    }

    function stAddress() external pure override returns (address) {
        return address(0);
    }

    function parentPool() external pure override returns (uint256) {
        return 0;
    }

    function burnForParentToken(uint256) external pure override returns (uint256) {
        revert();
    }
}
