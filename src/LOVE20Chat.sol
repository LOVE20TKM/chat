// SPDX-License-Identifier: MIT
pragma solidity =0.8.17;

import {Phase} from "./Phase.sol";
import {ILOVE20Token} from "./interfaces/ILOVE20Token.sol";
import {ILOVE20Chat} from "./interfaces/ILOVE20Chat.sol";
import {IPhase} from "./interfaces/IPhase.sol";

/**
 * @title LOVE20Chat
 * @notice P2P chat-on-chain in LOVE20 ecosystem
 */
contract LOVE20Chat is Phase, ILOVE20Chat {
    ILOVE20Token public immutable token;

    constructor(
        address token_,
        uint256 originBlocks_,
        uint256 phaseBlocks_
    ) Phase(originBlocks_, phaseBlocks_) {
        if (token_ == address(0)) revert InvalidToken();
        token = ILOVE20Token(token_);
    }
}
