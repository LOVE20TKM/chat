// SPDX-License-Identifier: MIT
pragma solidity =0.8.17;

import {Test} from "forge-std/Test.sol";
import {LOVE20Chat} from "../src/LOVE20Chat.sol";

/**
 * @title LOVE20ChatTest
 * @notice Test suite for LOVE20Chat
 */
contract LOVE20ChatTest is Test {
    LOVE20Chat public chat;

    function setUp() public {
        chat = new LOVE20Chat();
    }

    function testPlaceholder() public view {
        assertEq(address(chat) != address(0), true);
    }
}
