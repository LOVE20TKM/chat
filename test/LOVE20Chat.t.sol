// SPDX-License-Identifier: MIT
pragma solidity =0.8.17;

import {Test} from "forge-std/Test.sol";
import {LOVE20Chat} from "../src/LOVE20Chat.sol";
import {ILOVE20Chat, ILOVE20ChatErrors} from "../src/interfaces/ILOVE20Chat.sol";
import {MockLOVE20Token} from "./mocks/MockLOVE20Token.sol";

contract LOVE20ChatTest is Test {
    MockLOVE20Token public token;
    LOVE20Chat public chat;

    address alice = address(0xa11ce);
    address bob = address(0xb0b);
    address carol = address(0xc4a01);

    function setUp() public {
        token = new MockLOVE20Token(1000e18);
        chat = new LOVE20Chat(address(token), 0, 30126);
        token.mint(alice, 500e18);
        token.mint(bob, 500e18);
    }

    function testConstructorStoresTokenAndPhase() public view {
        assertEq(address(chat.token()), address(token));
        assertEq(chat.originBlocks(), 0);
        assertEq(chat.phaseBlocks(), 30126);
    }

    // Task 3: Config
    function testSetFee() public {
        vm.prank(alice);
        chat.setFee(1e18);
        assertEq(chat.getFee(alice), 1e18);
    }

    function testSetFeeFor_unauthorizedReverts() public {
        vm.prank(bob);
        vm.expectRevert(ILOVE20ChatErrors.Unauthorized.selector);
        chat.setFeeFor(alice, 1e18);
    }

    function testSetFeeFor_asReceiver() public {
        vm.prank(alice);
        chat.setFeeFor(alice, 1e18);
        assertEq(chat.getFee(alice), 1e18);
    }

    function testSetFeeFor_asDelegate() public {
        vm.prank(alice);
        chat.setDelegate(bob);
        vm.prank(bob);
        chat.setFeeFor(alice, 2e18);
        assertEq(chat.getFee(alice), 2e18);
    }

    function testSetFeeFor_receiverZeroReverts() public {
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.setFeeFor(address(0), 1e18);
    }

    function testSetPublicKey() public {
        bytes memory pk65 = new bytes(65);
        vm.prank(alice);
        chat.setPublicKey(pk65);
        assertEq(chat.getPublicKey(alice), pk65);
    }

    function testSetPublicKey_invalidLengthReverts() public {
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidPublicKey.selector);
        chat.setPublicKey(hex"01"); // 1 byte
    }

    function testAddFriends() public {
        address[] memory addrs = new address[](2);
        addrs[0] = bob;
        addrs[1] = carol;
        vm.prank(alice);
        chat.addFriends(addrs);
        assertTrue(chat.isFriend(alice, bob));
        assertTrue(chat.isFriend(alice, carol));
        assertEq(chat.getFriendsCount(alice), 2);
    }

    function testAddFriends_emptyNoOp() public {
        address[] memory addrs;
        vm.prank(alice);
        chat.addFriends(addrs); // no revert
        assertEq(chat.getFriendsCount(alice), 0);
    }

    function testAddFriends_duplicateNoOp() public {
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(alice);
        chat.addFriends(addrs);
        vm.prank(alice);
        chat.addFriends(addrs); // duplicate, no-op
        assertEq(chat.getFriendsCount(alice), 1);
    }

    function testAddFriends_removesFromBlacklistFirst() public {
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(alice);
        chat.addToBlacklist(addrs);
        assertTrue(chat.isBlacklisted(alice, bob));
        vm.prank(alice);
        chat.addFriends(addrs);
        assertTrue(chat.isFriend(alice, bob));
        assertFalse(chat.isBlacklisted(alice, bob));
    }

    function testRemoveFriends() public {
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(alice);
        chat.addFriends(addrs);
        vm.prank(alice);
        chat.removeFriends(addrs);
        assertFalse(chat.isFriend(alice, bob));
    }

    function testRemoveFriends_nonexistentNoOp() public {
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(alice);
        chat.removeFriends(addrs); // bob not in list, no-op
        assertEq(chat.getFriendsCount(alice), 0);
    }

    function testAddToBlacklist_removesFromFriendsFirst() public {
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(alice);
        chat.addFriends(addrs);
        vm.prank(alice);
        chat.addToBlacklist(addrs);
        assertTrue(chat.isBlacklisted(alice, bob));
        assertFalse(chat.isFriend(alice, bob));
    }

    function testSetDelegate() public {
        vm.prank(alice);
        chat.setDelegate(bob);
        assertEq(chat.getDelegate(alice), bob);
    }

    function testSetDelegate_zeroClears() public {
        vm.prank(alice);
        chat.setDelegate(bob);
        vm.prank(alice);
        chat.setDelegate(address(0));
        assertEq(chat.getDelegate(alice), address(0));
    }

    // Task 4: send (1v1)
    function testSend_friendNoFee_messageStored() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(addrs); // bob adds alice as friend; when alice sends to bob, fee=0
        vm.prank(alice);
        chat.send(bob, "hi", false, 0, "");
        ILOVE20Chat.Message memory m = chat.getMessage(1);
        assertEq(m.body, "hi");
        assertEq(m.encrypted, false);
        assertEq(m.extraFormat, 0);
        assertEq(m.extraData.length, 0);
        ILOVE20Chat.Delivery memory d = chat.getDeliveryById(1);
        assertEq(d.messageId, 1);
        assertEq(d.sender, alice);
        assertEq(d.receiver, bob);
    }

    // Task 5: Fee logic
    function testSend_nonFriend_paysConfigFee() public {
        vm.prank(bob);
        chat.setFee(10e18);
        vm.prank(alice);
        token.approve(address(chat), 10e18);
        uint256 aliceBefore = token.balanceOf(alice);
        uint256 bobBefore = token.balanceOf(bob);
        vm.prank(alice);
        chat.send(bob, "hi", false, 0, "");
        uint256 burnAmount = 10e18 / 100;
        uint256 receiverAmount = 10e18 - burnAmount;
        assertEq(token.balanceOf(alice), aliceBefore - 10e18);
        assertEq(token.balanceOf(bob), bobBefore + receiverAmount);
        assertEq(token.totalSupply(), 1000e18 - burnAmount);
    }

    function testSend_configFeeZero_usesDefaultFormula() public {
        MockLOVE20Token t = new MockLOVE20Token(100e18);
        LOVE20Chat c = new LOVE20Chat(address(t), 0, 30126);
        t.mint(alice, 50e18);
        uint256 defaultFee = (100e18 - 50e18) * 1e18 / 100e18; // 0.5e18
        assertEq(c.getDefaultFee(), defaultFee);
        vm.prank(alice);
        t.approve(address(c), defaultFee);
        vm.prank(alice);
        c.send(bob, "hi", false, 0, "");
        uint256 burnAmount = defaultFee / 100;
        uint256 expectedReceiver = defaultFee - burnAmount;
        assertEq(t.balanceOf(bob), expectedReceiver);
    }

    function testSend_feeZero_skipsTransfer() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(addrs);
        uint256 aliceBefore = token.balanceOf(alice);
        vm.prank(alice);
        chat.send(bob, "hi", false, 0, "");
        assertEq(token.balanceOf(alice), aliceBefore);
    }

    function testSend_feeNotMultipleOf100_noRemainder() public {
        vm.prank(bob);
        chat.setFee(123);
        vm.prank(alice);
        token.approve(address(chat), 123);
        uint256 bobBefore = token.balanceOf(bob);
        vm.prank(alice);
        chat.send(bob, "x", false, 0, "");
        uint256 burnAmount = uint256(123) / 100;
        uint256 expectedReceiver = 123 - burnAmount;
        assertEq(token.balanceOf(bob), bobBefore + expectedReceiver);
    }

    // Task 6: sendToMany, sendBroadcast
    function testSendToMany() public {
        address[] memory receivers = new address[](2);
        receivers[0] = bob;
        receivers[1] = carol;
        bytes[] memory bodies = new bytes[](2);
        bodies[0] = "hi bob";
        bodies[1] = "hi carol";
        bool[] memory encrypted = new bool[](2);
        encrypted[0] = false;
        encrypted[1] = false;
        uint8[] memory extraFormat = new uint8[](2);
        extraFormat[0] = 0;
        extraFormat[1] = 0;
        bytes[] memory extraData = new bytes[](2);
        extraData[0] = "";
        extraData[1] = "";
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(addrs);
        vm.prank(carol);
        chat.addFriends(addrs);
        vm.prank(alice);
        chat.sendToMany(receivers, bodies, encrypted, extraFormat, extraData);
        assertEq(chat.getMessage(1).body, "hi bob");
        assertEq(chat.getMessage(2).body, "hi carol");
    }

    function testSendToMany_emptyReverts() public {
        address[] memory receivers;
        bytes[] memory bodies;
        bool[] memory encrypted;
        uint8[] memory extraFormat;
        bytes[] memory extraData;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.sendToMany(receivers, bodies, encrypted, extraFormat, extraData);
    }

    function testSendToMany_lengthMismatchReverts() public {
        address[] memory receivers = new address[](1);
        receivers[0] = bob;
        bytes[] memory bodies = new bytes[](2);
        bodies[0] = "a";
        bodies[1] = "b";
        bool[] memory encrypted = new bool[](1);
        uint8[] memory extraFormat = new uint8[](1);
        bytes[] memory extraData = new bytes[](1);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.ArraysLengthMismatch.selector);
        chat.sendToMany(receivers, bodies, encrypted, extraFormat, extraData);
    }

    function testSendBroadcast() public {
        address[] memory receivers = new address[](2);
        receivers[0] = bob;
        receivers[1] = carol;
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(addrs);
        vm.prank(carol);
        chat.addFriends(addrs);
        vm.prank(alice);
        chat.sendBroadcast(receivers, "hello all", false, 0, "");
        assertEq(chat.getMessage(1).body, "hello all");
        assertEq(chat.getDeliveryById(1).receiver, bob);
        assertEq(chat.getDeliveryById(2).receiver, carol);
        assertEq(chat.getDeliveryById(1).messageId, 1);
        assertEq(chat.getDeliveryById(2).messageId, 1);
    }

    // Task 7: sendBroadcastByMessageId
    function testSendBroadcastByMessageId() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(addrs);
        vm.prank(carol);
        chat.addFriends(addrs);
        vm.prank(alice);
        chat.send(bob, "original", false, 0, "");
        uint256 messageId = 1;
        address[] memory receivers = new address[](2);
        receivers[0] = bob;
        receivers[1] = carol;
        vm.prank(alice);
        chat.sendBroadcastByMessageId(receivers, messageId);
        assertEq(chat.getMessage(1).body, "original");
        assertEq(chat.getDeliveryById(2).receiver, bob);
        assertEq(chat.getDeliveryById(3).receiver, carol);
        assertEq(chat.getDeliveryById(2).messageId, 1);
        assertEq(chat.getDeliveryById(3).messageId, 1);
    }

    function testSendBroadcastByMessageId_encryptedReverts() public {
        vm.prank(alice);
        chat.send(bob, "secret", true, 0, "");
        address[] memory receivers = new address[](1);
        receivers[0] = carol;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidMessageForRef.selector);
        chat.sendBroadcastByMessageId(receivers, 1);
    }

    function testSendBroadcastByMessageId_messageNotFoundReverts() public {
        address[] memory receivers = new address[](1);
        receivers[0] = bob;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.MessageNotFound.selector);
        chat.sendBroadcastByMessageId(receivers, 999);
    }

    // Task 8: View functions
    function testGetFriends_pagination() public {
        address[] memory addrs = new address[](3);
        addrs[0] = alice;
        addrs[1] = bob;
        addrs[2] = carol;
        vm.prank(address(0x1));
        chat.addFriends(addrs);
        (address[] memory page, bool hasMore) = chat.getFriends(address(0x1), 0, 2);
        assertEq(page.length, 2);
        assertEq(page[0], alice);
        assertEq(page[1], bob);
        assertTrue(hasMore);
        (page, hasMore) = chat.getFriends(address(0x1), 2, 10);
        assertEq(page.length, 1);
        assertEq(page[0], carol);
        assertFalse(hasMore);
    }

    function testGetReceiverDeliveries() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(addrs);
        vm.prank(alice);
        chat.send(bob, "hi", false, 0, "");
        vm.prank(carol);
        chat.send(bob, "hey", false, 0, "");
        (ILOVE20Chat.Delivery[] memory dels, bool hasMore) = chat.getReceiverDeliveries(bob, 0, address(0), 0, 10);
        assertEq(dels.length, 2);
        assertFalse(hasMore);
        (dels, hasMore) = chat.getReceiverDeliveries(bob, 0, alice, 0, 10);
        assertEq(dels.length, 1);
        assertEq(dels[0].sender, alice);
        assertEq(chat.getMessage(dels[0].messageId).body, "hi");
    }

    // Task 9: Boundary tests
    function testConstructor_tokenZeroReverts() public {
        vm.expectRevert(ILOVE20ChatErrors.InvalidToken.selector);
        new LOVE20Chat(address(0), 0, 30126);
    }

    function testSend_receiverZeroReverts() public {
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.send(address(0), "hi", false, 0, "");
    }

    function testSend_blacklistReverts() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addToBlacklist(addrs);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.SenderBlacklisted.selector);
        chat.send(bob, "hi", false, 0, "");
    }

    function testSend_messageTooLargeReverts() public {
        bytes memory large = new bytes(33000);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.MessageTooLarge.selector);
        chat.send(bob, large, false, 0, "");
    }

    function testGetMessage_zeroReverts() public {
        vm.expectRevert(ILOVE20ChatErrors.MessageNotFound.selector);
        chat.getMessage(0);
    }

    function testGetDeliveryById_zeroReverts() public {
        vm.expectRevert(ILOVE20ChatErrors.MessageNotFound.selector);
        chat.getDeliveryById(0);
    }

    function testSendToMany_receiverZeroReverts() public {
        address[] memory receivers = new address[](2);
        receivers[0] = bob;
        receivers[1] = address(0);
        bytes[] memory bodies = new bytes[](2);
        bodies[0] = "a";
        bodies[1] = "b";
        bool[] memory encrypted = new bool[](2);
        uint8[] memory extraFormat = new uint8[](2);
        bytes[] memory extraData = new bytes[](2);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.sendToMany(receivers, bodies, encrypted, extraFormat, extraData);
    }

    function testSendBroadcast_receiverZeroReverts() public {
        address[] memory receivers = new address[](2);
        receivers[0] = address(0);
        receivers[1] = bob;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.sendBroadcast(receivers, "hi", false, 0, "");
    }

    function testSendBroadcastByMessageId_receiverZeroReverts() public {
        vm.prank(alice);
        chat.send(bob, "m", false, 0, "");
        address[] memory receivers = new address[](2);
        receivers[0] = carol;
        receivers[1] = address(0);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.sendBroadcastByMessageId(receivers, 1);
    }

    function testSendBroadcast_receiversDuplicateNoRevert() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(addrs);
        address[] memory receivers = new address[](2);
        receivers[0] = bob;
        receivers[1] = bob;
        vm.prank(alice);
        chat.sendBroadcast(receivers, "dup", false, 0, "");
        assertEq(chat.getDeliveryById(1).receiver, bob);
        assertEq(chat.getDeliveryById(2).receiver, bob);
    }

    function testMaxSupplyEqualsTotalSupply_feeZero() public {
        MockLOVE20Token t = new MockLOVE20Token(100e18);
        LOVE20Chat c = new LOVE20Chat(address(t), 0, 30126);
        t.mint(alice, 100e18);
        assertEq(c.getDefaultFee(), 0);
    }
}
