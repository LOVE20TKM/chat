// SPDX-License-Identifier: MIT
pragma solidity =0.8.17;

import {Test} from "forge-std/Test.sol";
import {LOVE20Chat} from "../src/LOVE20Chat.sol";
import {MockLOVE20Token} from "./mocks/MockLOVE20Token.sol";

contract LOVE20ChatTest is Test {
    MockLOVE20Token public token;
    LOVE20Chat public chat;

    function setUp() public {
        token = new MockLOVE20Token(100e18);
        chat = new LOVE20Chat(address(token), 0, 30126);
    }

    function testConstructorStoresTokenAndPhase() public view {
        assertEq(address(chat.token()), address(token));
        assertEq(chat.originBlocks(), 0);
        assertEq(chat.phaseBlocks(), 30126);
    }
}
