// SPDX-License-Identifier: MIT
pragma solidity =0.8.17;

import {Test} from "forge-std/Test.sol";
import {LOVE20Chat} from "../src/LOVE20Chat.sol";
import {
    ILOVE20Chat,
    ILOVE20ChatErrors
} from "../src/interfaces/ILOVE20Chat.sol";
import {IPhaseErrors} from "../src/interfaces/IPhase.sol";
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
        assertEq(chat.LOVE20_TOKEN_ADDRESS(), address(token));
        assertEq(chat.originBlocks(), 0);
        assertEq(chat.phaseBlocks(), 30126);
    }

    // Task 3: Config
    function testSetFee() public {
        vm.prank(alice);
        chat.setFee(alice, 1e18);
        assertEq(chat.getFee(alice), 1e18);
    }

    function testSetFee_unauthorizedReverts() public {
        vm.prank(bob);
        vm.expectRevert(ILOVE20ChatErrors.Unauthorized.selector);
        chat.setFee(alice, 1e18);
    }

    function testSetFee_asDelegate() public {
        vm.prank(alice);
        chat.setDelegate(alice, bob);
        vm.prank(bob);
        chat.setFee(alice, 2e18);
        assertEq(chat.getFee(alice), 2e18);
    }

    function testSetFee_accountZeroReverts() public {
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.setFee(address(0), 1e18);
    }

    function testSetPublicKey() public {
        bytes memory pk65 = new bytes(65);
        vm.prank(alice);
        chat.setPublicKey(alice, pk65);
        assertEq(chat.getPublicKey(alice), pk65);
    }

    function testSetPublicKey_invalidLengthReverts() public {
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidPublicKey.selector);
        chat.setPublicKey(alice, hex"01"); // 1 byte
    }

    function testSetPublicKey_clearWithEmptyBytes() public {
        bytes memory pk65 = new bytes(65);
        vm.prank(alice);
        chat.setPublicKey(alice, pk65);
        assertEq(chat.getPublicKey(alice).length, 65);
        vm.prank(alice);
        chat.setPublicKey(alice, "");
        assertEq(chat.getPublicKey(alice).length, 0);
    }

    function testSetPublicKey_asDelegate() public {
        vm.prank(alice);
        chat.setDelegate(alice, bob);
        bytes memory pk65 = new bytes(65);
        vm.prank(bob);
        chat.setPublicKey(alice, pk65);
        assertEq(chat.getPublicKey(alice), pk65);
    }

    function testSetPublicKey_unauthorizedReverts() public {
        vm.prank(bob);
        vm.expectRevert(ILOVE20ChatErrors.Unauthorized.selector);
        chat.setPublicKey(alice, new bytes(65));
    }

    function testSetPublicKey_accountZeroReverts() public {
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.setPublicKey(address(0), new bytes(65));
    }

    function testAddFriends() public {
        address[] memory addrs = new address[](2);
        addrs[0] = bob;
        addrs[1] = carol;
        vm.prank(alice);
        chat.addFriends(alice, addrs);
        assertTrue(chat.isFriend(alice, bob));
        assertTrue(chat.isFriend(alice, carol));
        assertEq(chat.getFriendsCount(alice), 2);
    }

    function testAddFriends_emptyNoOp() public {
        address[] memory addrs;
        vm.prank(alice);
        chat.addFriends(alice, addrs); // no revert
        assertEq(chat.getFriendsCount(alice), 0);
    }

    function testAddFriends_duplicateNoOp() public {
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(alice);
        chat.addFriends(alice, addrs);
        vm.prank(alice);
        chat.addFriends(alice, addrs); // duplicate, no-op
        assertEq(chat.getFriendsCount(alice), 1);
    }

    function testAddFriends_withZeroAddress_reverts() public {
        address[] memory addrs = new address[](2);
        addrs[0] = bob;
        addrs[1] = address(0);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.addFriends(alice, addrs);
    }

    function testAddFriends_removesFromBlacklistFirst() public {
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(alice);
        chat.addToBlacklist(alice, addrs);
        assertTrue(chat.isBlacklisted(alice, bob));
        vm.prank(alice);
        chat.addFriends(alice, addrs);
        assertTrue(chat.isFriend(alice, bob));
        assertFalse(chat.isBlacklisted(alice, bob));
    }

    function testRemoveFriends() public {
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(alice);
        chat.addFriends(alice, addrs);
        vm.prank(alice);
        chat.removeFriends(alice, addrs);
        assertFalse(chat.isFriend(alice, bob));
    }

    function testRemoveFriends_withZeroAddress_noOp() public {
        address[] memory addrs = new address[](1);
        addrs[0] = address(0);
        vm.prank(alice);
        chat.removeFriends(alice, addrs);
        assertEq(chat.getFriendsCount(alice), 0);
    }

    function testRemoveFriends_nonexistentNoOp() public {
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(alice);
        chat.removeFriends(alice, addrs); // bob not in list, no-op
        assertEq(chat.getFriendsCount(alice), 0);
    }

    function testAddToBlacklist_withZeroAddress_reverts() public {
        address[] memory addrs = new address[](1);
        addrs[0] = address(0);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.addToBlacklist(alice, addrs);
    }

    function testAddToBlacklist_removesFromFriendsFirst() public {
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(alice);
        chat.addFriends(alice, addrs);
        vm.prank(alice);
        chat.addToBlacklist(alice, addrs);
        assertTrue(chat.isBlacklisted(alice, bob));
        assertFalse(chat.isFriend(alice, bob));
    }

    function testAddToBlacklist_asDelegate() public {
        vm.prank(alice);
        chat.setDelegate(alice, carol);
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(carol);
        chat.addToBlacklist(alice, addrs);
        assertTrue(chat.isBlacklisted(alice, bob));
    }

    function testAddToBlacklist_unauthorizedReverts() public {
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(bob);
        vm.expectRevert(ILOVE20ChatErrors.Unauthorized.selector);
        chat.addToBlacklist(alice, addrs);
    }

    function testAddToBlacklist_emptyNoOp() public {
        address[] memory addrs;
        vm.prank(alice);
        chat.addToBlacklist(alice, addrs);
        assertEq(chat.getBlacklistCount(alice), 0);
    }

    function testRemoveFromBlacklist_withZeroAddress_noOp() public {
        address[] memory addrs = new address[](1);
        addrs[0] = address(0);
        vm.prank(alice);
        chat.removeFromBlacklist(alice, addrs);
        assertEq(chat.getBlacklistCount(alice), 0);
    }

    function testRemoveFromBlacklist_asDelegate() public {
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(alice);
        chat.addToBlacklist(alice, addrs);
        vm.prank(alice);
        chat.setDelegate(alice, carol);
        vm.prank(carol);
        chat.removeFromBlacklist(alice, addrs);
        assertFalse(chat.isBlacklisted(alice, bob));
    }

    function testRemoveFromBlacklist_unauthorizedReverts() public {
        address[] memory addrs = new address[](1);
        addrs[0] = bob;
        vm.prank(alice);
        chat.addToBlacklist(alice, addrs);
        vm.prank(bob);
        vm.expectRevert(ILOVE20ChatErrors.Unauthorized.selector);
        chat.removeFromBlacklist(alice, addrs);
    }

    function testSetDelegate() public {
        vm.prank(alice);
        chat.setDelegate(alice, bob);
        assertEq(chat.getDelegate(alice), bob);
    }

    function testSetDelegate_zeroClears() public {
        vm.prank(alice);
        chat.setDelegate(alice, bob);
        vm.prank(alice);
        chat.setDelegate(alice, address(0));
        assertEq(chat.getDelegate(alice), address(0));
    }

    function testSetDelegate_selfReverts() public {
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidDelegate.selector);
        chat.setDelegate(alice, alice);
    }

    function testSetDelegate_accountZeroReverts() public {
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.setDelegate(address(0), bob);
    }

    // Task 4: send (1v1)
    function testSend_senderZeroReverts() public {
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidSender.selector);
        chat.send(address(0), bob, "hi", false, 0, "");
    }

    function testSend_unauthorizedReverts() public {
        vm.prank(bob);
        vm.expectRevert(ILOVE20ChatErrors.Unauthorized.selector);
        chat.send(alice, carol, "hi", false, 0, "");
    }

    function testSend_asDelegate() public {
        vm.prank(alice);
        chat.setDelegate(alice, bob);
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(carol);
        chat.addFriends(carol, addrs);
        vm.prank(bob);
        chat.send(alice, carol, "from delegate", false, 0, "");
        ILOVE20Chat.Delivery memory d = chat.getDeliveryById(1);
        assertEq(d.sender, alice);
        assertEq(d.receiver, carol);
        assertEq(chat.getMessage(1).body, "from delegate");
    }

    function testSend_friendNoFee_messageStored() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs); // bob adds alice as friend; when alice sends to bob, fee=0
        vm.prank(alice);
        chat.send(alice, bob, "hi", false, 0, "");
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
        chat.setFee(bob, 10e18);
        vm.prank(alice);
        token.approve(address(chat), 10e18);
        uint256 aliceBefore = token.balanceOf(alice);
        uint256 bobBefore = token.balanceOf(bob);
        vm.prank(alice);
        chat.send(alice, bob, "hi", false, 0, "");
        uint256 burnAmount = (10e18 * chat.BURN_BPS()) / 10_000;
        uint256 receiverAmount = 10e18 - burnAmount;
        assertEq(token.balanceOf(alice), aliceBefore - 10e18);
        assertEq(token.balanceOf(bob), bobBefore + receiverAmount);
        assertEq(token.totalSupply(), 1000e18 - burnAmount);
    }

    function testSend_configFeeZero_usesDefaultFormula() public {
        MockLOVE20Token t = new MockLOVE20Token(100e18);
        LOVE20Chat c = new LOVE20Chat(address(t), 0, 30126);
        t.mint(alice, 50e18);
        uint256 defaultFee = ((100e18 - 50e18) * 1e18) / 100e18; // 0.5e18
        assertEq(c.getDefaultFee(), defaultFee);
        vm.prank(alice);
        t.approve(address(c), defaultFee);
        vm.prank(alice);
        c.send(alice, bob, "hi", false, 0, "");
        uint256 burnAmount = (defaultFee * c.BURN_BPS()) / 10_000;
        uint256 expectedReceiver = defaultFee - burnAmount;
        assertEq(t.balanceOf(bob), expectedReceiver);
    }

    function testSend_feeZero_skipsTransfer() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        uint256 aliceBefore = token.balanceOf(alice);
        vm.prank(alice);
        chat.send(alice, bob, "hi", false, 0, "");
        assertEq(token.balanceOf(alice), aliceBefore);
    }

    function testSend_feeNotMultipleOf100_noRemainder() public {
        vm.prank(bob);
        chat.setFee(bob, 123);
        vm.prank(alice);
        token.approve(address(chat), 123);
        uint256 bobBefore = token.balanceOf(bob);
        vm.prank(alice);
        chat.send(alice, bob, "x", false, 0, "");
        uint256 burnAmount = (123 * chat.BURN_BPS()) / 10_000;
        uint256 expectedReceiver = 123 - burnAmount;
        assertEq(token.balanceOf(bob), bobBefore + expectedReceiver);
    }

    function testSend_feePaid_contractHoldsNoTokens() public {
        vm.prank(bob);
        chat.setFee(bob, 10e18);
        vm.prank(alice);
        token.approve(address(chat), 10e18);
        vm.prank(alice);
        chat.send(alice, bob, "hi", false, 0, "");
        assertEq(token.balanceOf(address(chat)), 0);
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
        chat.addFriends(bob, addrs);
        vm.prank(carol);
        chat.addFriends(carol, addrs);
        vm.prank(alice);
        chat.sendToMany(
            alice,
            receivers,
            bodies,
            encrypted,
            extraFormat,
            extraData
        );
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
        vm.expectRevert(ILOVE20ChatErrors.EmptyReceivers.selector);
        chat.sendToMany(
            alice,
            receivers,
            bodies,
            encrypted,
            extraFormat,
            extraData
        );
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
        chat.sendToMany(
            alice,
            receivers,
            bodies,
            encrypted,
            extraFormat,
            extraData
        );
    }

    function testSendToMany_senderZeroReverts() public {
        address[] memory receivers = new address[](1);
        receivers[0] = bob;
        bytes[] memory bodies = new bytes[](1);
        bodies[0] = "hi";
        bool[] memory encrypted = new bool[](1);
        uint8[] memory extraFormat = new uint8[](1);
        bytes[] memory extraData = new bytes[](1);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidSender.selector);
        chat.sendToMany(
            address(0),
            receivers,
            bodies,
            encrypted,
            extraFormat,
            extraData
        );
    }

    function testSendToMany_unauthorizedReverts() public {
        address[] memory receivers = new address[](1);
        receivers[0] = bob;
        bytes[] memory bodies = new bytes[](1);
        bodies[0] = "hi";
        bool[] memory encrypted = new bool[](1);
        uint8[] memory extraFormat = new uint8[](1);
        bytes[] memory extraData = new bytes[](1);
        vm.prank(carol);
        vm.expectRevert(ILOVE20ChatErrors.Unauthorized.selector);
        chat.sendToMany(
            alice,
            receivers,
            bodies,
            encrypted,
            extraFormat,
            extraData
        );
    }

    function testSendToMany_messageTooLargeReverts() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        vm.prank(carol);
        chat.addFriends(carol, addrs);
        address[] memory receivers = new address[](2);
        receivers[0] = bob;
        receivers[1] = carol;
        bytes[] memory bodies = new bytes[](2);
        bodies[0] = "hi bob";
        bodies[1] = new bytes(chat.MAX_MESSAGE_SIZE() + 1);
        bool[] memory encrypted = new bool[](2);
        uint8[] memory extraFormat = new uint8[](2);
        bytes[] memory extraData = new bytes[](2);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.MessageTooLarge.selector);
        chat.sendToMany(alice, receivers, bodies, encrypted, extraFormat, extraData);
    }

    function testSendToMany_someReceiverBlacklisted_reverts() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        vm.prank(carol);
        chat.addToBlacklist(carol, addrs);
        address[] memory receivers = new address[](2);
        receivers[0] = bob;
        receivers[1] = carol;
        bytes[] memory bodies = new bytes[](2);
        bodies[0] = "hi bob";
        bodies[1] = "hi carol";
        bool[] memory encrypted = new bool[](2);
        uint8[] memory extraFormat = new uint8[](2);
        bytes[] memory extraData = new bytes[](2);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.SenderBlacklisted.selector);
        chat.sendToMany(
            alice,
            receivers,
            bodies,
            encrypted,
            extraFormat,
            extraData
        );
    }

    function testSendBroadcast() public {
        address[] memory receivers = new address[](2);
        receivers[0] = bob;
        receivers[1] = carol;
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        vm.prank(carol);
        chat.addFriends(carol, addrs);
        vm.prank(alice);
        chat.sendBroadcast(alice, receivers, "hello all", false, 0, "");
        assertEq(chat.getMessage(1).body, "hello all");
        assertEq(chat.getDeliveryById(1).receiver, bob);
        assertEq(chat.getDeliveryById(2).receiver, carol);
        assertEq(chat.getDeliveryById(1).messageId, 1);
        assertEq(chat.getDeliveryById(2).messageId, 1);
    }

    function testSendBroadcast_senderZeroReverts() public {
        address[] memory receivers = new address[](1);
        receivers[0] = bob;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidSender.selector);
        chat.sendBroadcast(address(0), receivers, "hi", false, 0, "");
    }

    function testSendBroadcast_unauthorizedReverts() public {
        address[] memory receivers = new address[](1);
        receivers[0] = bob;
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        vm.prank(carol);
        vm.expectRevert(ILOVE20ChatErrors.Unauthorized.selector);
        chat.sendBroadcast(alice, receivers, "hi", false, 0, "");
    }

    function testSendBroadcast_someReceiverBlacklisted_reverts() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        vm.prank(carol);
        chat.addToBlacklist(carol, addrs);
        address[] memory receivers = new address[](2);
        receivers[0] = bob;
        receivers[1] = carol;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.SenderBlacklisted.selector);
        chat.sendBroadcast(alice, receivers, "hello", false, 0, "");
    }

    // Task 7: sendBroadcastByMessageId
    function testSendBroadcastByMessageId() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        vm.prank(carol);
        chat.addFriends(carol, addrs);
        vm.prank(alice);
        chat.send(alice, bob, "original", false, 0, "");
        uint256 messageId = 1;
        address[] memory receivers = new address[](2);
        receivers[0] = bob;
        receivers[1] = carol;
        vm.prank(alice);
        chat.sendBroadcastByMessageId(alice, receivers, messageId);
        assertEq(chat.getMessage(1).body, "original");
        assertEq(chat.getDeliveryById(2).receiver, bob);
        assertEq(chat.getDeliveryById(3).receiver, carol);
        assertEq(chat.getDeliveryById(2).messageId, 1);
        assertEq(chat.getDeliveryById(3).messageId, 1);
    }

    function testSendBroadcastByMessageId_senderZeroReverts() public {
        vm.prank(alice);
        chat.send(alice, bob, "original", false, 0, "");
        address[] memory receivers = new address[](1);
        receivers[0] = carol;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidSender.selector);
        chat.sendBroadcastByMessageId(address(0), receivers, 1);
    }

    function testSendBroadcastByMessageId_encryptedReverts() public {
        vm.prank(alice);
        chat.send(alice, bob, "secret", true, 0, "");
        address[] memory receivers = new address[](1);
        receivers[0] = carol;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidMessageForRef.selector);
        chat.sendBroadcastByMessageId(alice, receivers, 1);
    }

    function testSendBroadcastByMessageId_messageNotFoundReverts() public {
        address[] memory receivers = new address[](1);
        receivers[0] = bob;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.MessageNotFound.selector);
        chat.sendBroadcastByMessageId(alice, receivers, 999);
    }

    function testSendBroadcastByMessageId_unauthorizedReverts() public {
        vm.prank(alice);
        chat.send(alice, bob, "original", false, 0, "");
        address[] memory receivers = new address[](1);
        receivers[0] = carol;
        vm.prank(carol);
        vm.expectRevert(ILOVE20ChatErrors.Unauthorized.selector);
        chat.sendBroadcastByMessageId(alice, receivers, 1);
    }

    function testSendBroadcastByMessageId_thirdPartyCanForwardAsSender()
        public
    {
        vm.prank(alice);
        chat.send(alice, bob, "original", false, 0, "");
        address[] memory addrs = new address[](1);
        addrs[0] = carol;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        address[] memory receivers = new address[](1);
        receivers[0] = bob;
        vm.prank(carol);
        chat.sendBroadcastByMessageId(carol, receivers, 1);
        ILOVE20Chat.Delivery memory d = chat.getDeliveryById(2);
        assertEq(d.sender, carol);
        assertEq(d.messageId, 1);
        assertEq(d.receiver, bob);
        assertEq(chat.getMessage(1).body, "original");
    }

    function testSendBroadcastByMessageId_someReceiverBlacklisted_reverts()
        public
    {
        vm.prank(alice);
        chat.send(alice, bob, "original", false, 0, "");
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        vm.prank(carol);
        chat.addToBlacklist(carol, addrs);
        address[] memory receivers = new address[](2);
        receivers[0] = bob;
        receivers[1] = carol;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.SenderBlacklisted.selector);
        chat.sendBroadcastByMessageId(alice, receivers, 1);
    }

    // Task 8: View functions
    function testGetFriends_pagination() public {
        address[] memory addrs = new address[](3);
        addrs[0] = alice;
        addrs[1] = bob;
        addrs[2] = carol;
        vm.prank(address(0x1));
        chat.addFriends(address(0x1), addrs);
        (address[] memory page, bool hasMore) = chat.getFriends(
            address(0x1),
            0,
            2
        );
        assertEq(page.length, 2);
        assertEq(page[0], alice);
        assertEq(page[1], bob);
        assertTrue(hasMore);
        (page, hasMore) = chat.getFriends(address(0x1), 2, 10);
        assertEq(page.length, 1);
        assertEq(page[0], carol);
        assertFalse(hasMore);
    }

    function testGetBlacklist_pagination() public {
        address[] memory addrs = new address[](3);
        addrs[0] = alice;
        addrs[1] = bob;
        addrs[2] = carol;
        vm.prank(address(0x1));
        chat.addToBlacklist(address(0x1), addrs);
        (address[] memory page, bool hasMore) = chat.getBlacklist(
            address(0x1),
            0,
            2
        );
        assertEq(page.length, 2);
        assertEq(page[0], alice);
        assertEq(page[1], bob);
        assertTrue(hasMore);
        (page, hasMore) = chat.getBlacklist(address(0x1), 2, 10);
        assertEq(page.length, 1);
        assertEq(page[0], carol);
        assertFalse(hasMore);
    }

    function testGetReceiverDeliveries_emptyRound() public view {
        (ILOVE20Chat.Delivery[] memory dels, bool hasMore) = chat
            .getReceiverDeliveries(bob, 0, 0, 10);
        assertEq(dels.length, 0);
        assertFalse(hasMore);
    }

    function testGetReceiverDeliveriesBySender_senderZeroReverts() public {
        vm.expectRevert(ILOVE20ChatErrors.InvalidSender.selector);
        chat.getReceiverDeliveriesBySender(bob, 0, address(0), 0, 10);
    }

    function testGetReceiverDeliveries() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        vm.prank(alice);
        chat.send(alice, bob, "hi", false, 0, "");
        vm.prank(carol);
        chat.send(carol, bob, "hey", false, 0, "");
        (ILOVE20Chat.Delivery[] memory dels, bool hasMore) = chat
            .getReceiverDeliveries(bob, 0, 0, 10);
        assertEq(dels.length, 2);
        assertFalse(hasMore);
        (dels, hasMore) = chat.getReceiverDeliveriesBySender(
            bob,
            0,
            alice,
            0,
            10
        );
        assertEq(dels.length, 1);
        assertEq(dels[0].sender, alice);
        assertEq(chat.getMessage(dels[0].messageId).body, "hi");
    }

    function testGetReceiverDeliveries_paginationHasMore() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        vm.prank(alice);
        chat.send(alice, bob, "1", false, 0, "");
        vm.prank(carol);
        chat.send(carol, bob, "2", false, 0, "");
        vm.prank(alice);
        chat.send(alice, bob, "3", false, 0, "");
        (ILOVE20Chat.Delivery[] memory dels, bool hasMore) = chat
            .getReceiverDeliveries(bob, 0, 0, 2);
        assertEq(dels.length, 2);
        assertTrue(hasMore);
        (dels, hasMore) = chat.getReceiverDeliveries(bob, 0, 2, 2);
        assertEq(dels.length, 1);
        assertFalse(hasMore);
        assertEq(chat.getMessage(dels[0].messageId).body, "3");
    }

    function testGetReceiverDeliveries_distinguishesRounds() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        vm.prank(alice);
        chat.send(alice, bob, "round0", false, 0, "");
        uint256 round0 = chat.currentRound();
        vm.roll(chat.phaseBlocks());
        uint256 round1 = chat.currentRound();
        assertEq(round1, round0 + 1, "round should advance");
        vm.prank(alice);
        chat.send(alice, bob, "round1", false, 0, "");
        (ILOVE20Chat.Delivery[] memory dels0, ) = chat.getReceiverDeliveries(
            bob,
            round0,
            0,
            10
        );
        (ILOVE20Chat.Delivery[] memory dels1, ) = chat.getReceiverDeliveries(
            bob,
            round1,
            0,
            10
        );
        assertEq(dels0.length, 1);
        assertEq(dels1.length, 1);
        assertEq(chat.getMessage(dels0[0].messageId).body, "round0");
        assertEq(chat.getMessage(dels1[0].messageId).body, "round1");
    }

    // Task 9: Boundary tests
    function testConstructor_tokenZeroReverts() public {
        vm.expectRevert(ILOVE20ChatErrors.InvalidToken.selector);
        new LOVE20Chat(address(0), 0, 30126);
    }

    function testSend_receiverZeroReverts() public {
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.send(alice, address(0), "hi", false, 0, "");
    }

    function testSend_blacklistReverts() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addToBlacklist(bob, addrs);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.SenderBlacklisted.selector);
        chat.send(alice, bob, "hi", false, 0, "");
    }

    function testSend_messageTooLargeReverts() public {
        bytes memory large = new bytes(chat.MAX_MESSAGE_SIZE() + 1);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.MessageTooLarge.selector);
        chat.send(alice, bob, large, false, 0, "");
    }

    function testGetMessage_zeroReverts() public {
        vm.expectRevert(ILOVE20ChatErrors.MessageNotFound.selector);
        chat.getMessage(0);
    }

    function testGetMessage_nonexistentReverts() public {
        vm.prank(alice);
        chat.send(alice, bob, "hi", false, 0, "");
        vm.expectRevert(ILOVE20ChatErrors.MessageNotFound.selector);
        chat.getMessage(999);
    }

    function testGetDeliveryById_zeroReverts() public {
        vm.expectRevert(ILOVE20ChatErrors.DeliveryNotFound.selector);
        chat.getDeliveryById(0);
    }

    function testGetDeliveryById_nonexistentReverts() public {
        vm.prank(alice);
        chat.send(alice, bob, "hi", false, 0, "");
        vm.expectRevert(ILOVE20ChatErrors.DeliveryNotFound.selector);
        chat.getDeliveryById(999);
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
        chat.sendToMany(
            alice,
            receivers,
            bodies,
            encrypted,
            extraFormat,
            extraData
        );
    }

    function testSendBroadcast_receiverZeroReverts() public {
        address[] memory receivers = new address[](2);
        receivers[0] = address(0);
        receivers[1] = bob;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.sendBroadcast(alice, receivers, "hi", false, 0, "");
    }

    function testSendBroadcast_emptyReverts() public {
        address[] memory receivers;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.EmptyReceivers.selector);
        chat.sendBroadcast(alice, receivers, "hi", false, 0, "");
    }

    function testSendBroadcastByMessageId_receiverZeroReverts() public {
        vm.prank(alice);
        chat.send(alice, bob, "m", false, 0, "");
        address[] memory receivers = new address[](2);
        receivers[0] = carol;
        receivers[1] = address(0);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.InvalidReceiver.selector);
        chat.sendBroadcastByMessageId(alice, receivers, 1);
    }

    function testSendBroadcastByMessageId_emptyReverts() public {
        vm.prank(alice);
        chat.send(alice, bob, "m", false, 0, "");
        address[] memory receivers;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.EmptyReceivers.selector);
        chat.sendBroadcastByMessageId(alice, receivers, 1);
    }

    function testSendBroadcastByMessageId_zeroMessageIdReverts() public {
        address[] memory receivers = new address[](1);
        receivers[0] = bob;
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.MessageNotFound.selector);
        chat.sendBroadcastByMessageId(alice, receivers, 0);
    }

    function testSendBroadcast_receiversDuplicateNoRevert() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        address[] memory receivers = new address[](2);
        receivers[0] = bob;
        receivers[1] = bob;
        vm.prank(alice);
        chat.sendBroadcast(alice, receivers, "dup", false, 0, "");
        assertEq(chat.getDeliveryById(1).receiver, bob);
        assertEq(chat.getDeliveryById(2).receiver, bob);
    }

    function testGetDefaultFee_maxSupplyZero() public {
        MockLOVE20Token t = new MockLOVE20Token(0);
        LOVE20Chat c = new LOVE20Chat(address(t), 0, 30126);
        assertEq(c.getDefaultFee(), 0);
    }

    function testMaxSupplyEqualsTotalSupply_feeZero() public {
        MockLOVE20Token t = new MockLOVE20Token(100e18);
        LOVE20Chat c = new LOVE20Chat(address(t), 0, 30126);
        t.mint(alice, 100e18);
        assertEq(c.getDefaultFee(), 0);
    }

    function testSend_beforeOriginBlocksReverts() public {
        LOVE20Chat c = new LOVE20Chat(address(token), 1000, 30126);
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        c.addFriends(bob, addrs);
        vm.prank(alice);
        vm.expectRevert(IPhaseErrors.RoundNotStarted.selector);
        c.send(alice, bob, "hi", false, 0, "");
    }

    function testSend_bodySmallExtraDataLarge_exceeds32KBReverts() public {
        bytes memory largeExtra = new bytes(32_769);
        vm.prank(alice);
        vm.expectRevert(ILOVE20ChatErrors.MessageTooLarge.selector);
        chat.send(alice, bob, "x", false, 0, largeExtra);
    }

    function testSend_messageExactly32KB_succeeds() public {
        address[] memory addrs = new address[](1);
        addrs[0] = alice;
        vm.prank(bob);
        chat.addFriends(bob, addrs);
        bytes memory body = new bytes(32_768);
        vm.prank(alice);
        chat.send(alice, bob, body, false, 0, "");
        assertEq(chat.getMessage(1).body.length, 32_768);
    }
}
