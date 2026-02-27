// SPDX-License-Identifier: MIT
pragma solidity =0.8.17;

import {Phase} from "./Phase.sol";
import {ILOVE20Token} from "./interfaces/ILOVE20Token.sol";
import {ILOVE20Chat} from "./interfaces/ILOVE20Chat.sol";
import {LOVE20ChatConstants} from "./libraries/LOVE20ChatConstants.sol";

/**
 * @title LOVE20Chat
 * @notice P2P chat-on-chain in LOVE20 ecosystem
 */
contract LOVE20Chat is Phase, ILOVE20Chat {
    ILOVE20Token public immutable token;

    mapping(address => uint256) public fee;
    mapping(address => bytes) public publicKey;
    mapping(address => mapping(address => bool)) public friends;
    mapping(address => address[]) public friendsList;
    mapping(address => mapping(address => bool)) public blacklist;
    mapping(address => address[]) public blacklistList;
    mapping(address => address) public delegate;

    uint256 private nextMessageId = 1;
    uint256 private nextDeliveryId = 1;
    mapping(uint256 => Message) private messages;
    mapping(uint256 => Delivery) private deliveries;
    mapping(address => mapping(uint256 => uint256[])) private receiverRoundDeliveryIds;
    mapping(address => mapping(uint256 => mapping(address => uint256[]))) private receiverRoundSenderDeliveryIds;

    constructor(
        address token_,
        uint256 originBlocks_,
        uint256 phaseBlocks_
    ) Phase(originBlocks_, phaseBlocks_) {
        if (token_ == address(0)) revert InvalidToken();
        token = ILOVE20Token(token_);
    }

    function _requireAuth(address receiver) internal view {
        if (msg.sender != receiver && msg.sender != delegate[receiver]) revert Unauthorized();
    }

    function setFee(uint256 feeWei) external {
        fee[msg.sender] = feeWei;
        emit FeeSet(msg.sender, feeWei);
    }

    function setFeeFor(address receiver, uint256 feeWei) external {
        if (receiver == address(0)) revert InvalidReceiver();
        _requireAuth(receiver);
        fee[receiver] = feeWei;
        emit FeeSet(receiver, feeWei);
    }

    function setPublicKey(bytes calldata pubKey) external {
        if (pubKey.length != 0 && pubKey.length != 65) revert InvalidPublicKey();
        publicKey[msg.sender] = pubKey;
        emit PublicKeySet(msg.sender, pubKey);
    }

    function setPublicKeyFor(address receiver, bytes calldata pubKey) external {
        if (receiver == address(0)) revert InvalidReceiver();
        _requireAuth(receiver);
        if (pubKey.length != 0 && pubKey.length != 65) revert InvalidPublicKey();
        publicKey[receiver] = pubKey;
        emit PublicKeySet(receiver, pubKey);
    }

    function addFriends(address[] calldata addrs) external {
        _addFriends(msg.sender, addrs);
    }

    function addFriendsFor(address receiver, address[] calldata addrs) external {
        if (receiver == address(0)) revert InvalidReceiver();
        _requireAuth(receiver);
        _addFriends(receiver, addrs);
    }

    function _addFriends(address receiver, address[] calldata addrs) internal {
        if (addrs.length == 0) return;
        for (uint256 i; i < addrs.length; i++) {
            address a = addrs[i];
            if (blacklist[receiver][a]) {
                _removeOneFromBlacklist(receiver, a);
            }
            if (!friends[receiver][a]) {
                friends[receiver][a] = true;
                friendsList[receiver].push(a);
            }
        }
        emit FriendsAdded(receiver, addrs);
    }

    function removeFriends(address[] calldata addrs) external {
        _removeFriends(msg.sender, addrs);
    }

    function removeFriendsFor(address receiver, address[] calldata addrs) external {
        if (receiver == address(0)) revert InvalidReceiver();
        _requireAuth(receiver);
        _removeFriends(receiver, addrs);
    }

    function _removeFriends(address receiver, address[] calldata addrs) internal {
        if (addrs.length == 0) return;
        for (uint256 i; i < addrs.length; i++) {
            _removeFriend(receiver, addrs[i]);
        }
        emit FriendsRemoved(receiver, addrs);
    }

    function _removeFriend(address receiver, address a) internal {
        if (!friends[receiver][a]) return;
        friends[receiver][a] = false;
        address[] storage list = friendsList[receiver];
        for (uint256 i; i < list.length; i++) {
            if (list[i] == a) {
                list[i] = list[list.length - 1];
                list.pop();
                break;
            }
        }
    }

    function addToBlacklist(address[] calldata addrs) external {
        _addToBlacklist(msg.sender, addrs);
    }

    function addToBlacklistFor(address receiver, address[] calldata addrs) external {
        if (receiver == address(0)) revert InvalidReceiver();
        _requireAuth(receiver);
        _addToBlacklist(receiver, addrs);
    }

    function _addToBlacklist(address receiver, address[] calldata addrs) internal {
        if (addrs.length == 0) return;
        for (uint256 i; i < addrs.length; i++) {
            address a = addrs[i];
            if (friends[receiver][a]) {
                _removeFriend(receiver, a);
            }
            if (!blacklist[receiver][a]) {
                blacklist[receiver][a] = true;
                blacklistList[receiver].push(a);
            }
        }
        emit BlacklistAdded(receiver, addrs);
    }

    function removeFromBlacklist(address[] calldata addrs) external {
        _removeFromBlacklist(msg.sender, addrs);
    }

    function removeFromBlacklistFor(address receiver, address[] calldata addrs) external {
        if (receiver == address(0)) revert InvalidReceiver();
        _requireAuth(receiver);
        _removeFromBlacklist(receiver, addrs);
    }

    function _removeFromBlacklist(address receiver, address[] calldata addrs) internal {
        if (addrs.length == 0) return;
        for (uint256 i; i < addrs.length; i++) {
            _removeOneFromBlacklist(receiver, addrs[i]);
        }
        emit BlacklistRemoved(receiver, addrs);
    }

    function _removeOneFromBlacklist(address receiver, address a) internal {
        if (!blacklist[receiver][a]) return;
        blacklist[receiver][a] = false;
        address[] storage list = blacklistList[receiver];
        for (uint256 i; i < list.length; i++) {
            if (list[i] == a) {
                list[i] = list[list.length - 1];
                list.pop();
                break;
            }
        }
    }

    function setDelegate(address delegate_) external {
        delegate[msg.sender] = delegate_;
        emit DelegateSet(msg.sender, delegate_);
    }

    function getDefaultFee() public view returns (uint256) {
        uint256 max = token.maxSupply();
        if (max == 0) return 0;
        return (max - token.totalSupply()) * 1e18 / max;
    }

    function getFee(address receiver) external view returns (uint256) {
        uint256 f = fee[receiver];
        return f > 0 ? f : getDefaultFee();
    }

    function getPublicKey(address receiver) external view returns (bytes memory) {
        return publicKey[receiver];
    }

    function getDelegate(address receiver) external view returns (address) {
        return delegate[receiver];
    }

    function isFriend(address receiver, address addr) external view returns (bool) {
        return friends[receiver][addr];
    }

    function isBlacklisted(address receiver, address addr) external view returns (bool) {
        return blacklist[receiver][addr];
    }

    function getFriendsCount(address receiver) external view returns (uint256) {
        return friendsList[receiver].length;
    }

    function getBlacklistCount(address receiver) external view returns (uint256) {
        return blacklistList[receiver].length;
    }

    function getFriends(address receiver, uint256 offset, uint256 limit)
        external
        view
        returns (address[] memory addrs, bool hasMore)
    {
        address[] storage list = friendsList[receiver];
        uint256 total = list.length;
        if (offset >= total || limit == 0) return (new address[](0), false);
        uint256 end = offset + limit;
        if (end > total) end = total;
        uint256 n = end - offset;
        addrs = new address[](n);
        for (uint256 i; i < n; i++) addrs[i] = list[offset + i];
        hasMore = end < total;
    }

    function getBlacklist(address receiver, uint256 offset, uint256 limit)
        external
        view
        returns (address[] memory addrs, bool hasMore)
    {
        address[] storage list = blacklistList[receiver];
        uint256 total = list.length;
        if (offset >= total || limit == 0) return (new address[](0), false);
        uint256 end = offset + limit;
        if (end > total) end = total;
        uint256 n = end - offset;
        addrs = new address[](n);
        for (uint256 i; i < n; i++) addrs[i] = list[offset + i];
        hasMore = end < total;
    }

    function getReceiverDeliveries(
        address receiver,
        uint256 round,
        address sender,
        uint256 offset,
        uint256 limit
    ) external view returns (Delivery[] memory result, bool hasMore) {
        uint256 total;
        if (sender == address(0)) {
            total = receiverRoundDeliveryIds[receiver][round].length;
        } else {
            total = receiverRoundSenderDeliveryIds[receiver][round][sender].length;
        }
        if (offset >= total || limit == 0) return (new Delivery[](0), false);
        uint256 end = offset + limit;
        if (end > total) end = total;
        uint256 n = end - offset;
        result = new Delivery[](n);
        for (uint256 i; i < n; i++) {
            uint256 id =
                sender == address(0)
                    ? receiverRoundDeliveryIds[receiver][round][offset + i]
                    : receiverRoundSenderDeliveryIds[receiver][round][sender][offset + i];
            result[i] = deliveries[id];
        }
        hasMore = end < total;
    }

    function send(
        address receiver,
        bytes calldata body,
        bool encrypted,
        uint8 extraFormat,
        bytes calldata extraData
    ) external {
        if (receiver == address(0)) revert InvalidReceiver();
        if (body.length + extraData.length > LOVE20ChatConstants.MAX_MESSAGE_SIZE) revert MessageTooLarge();
        if (blacklist[receiver][msg.sender]) revert SenderBlacklisted();

        uint256 feeWei = friends[receiver][msg.sender] ? 0 : (fee[receiver] > 0 ? fee[receiver] : getDefaultFee());
        _processFee(msg.sender, receiver, feeWei);

        uint256 round = currentRound();
        uint256 messageId = nextMessageId++;
        messages[messageId] = Message({
            body: body,
            encrypted: encrypted,
            extraFormat: extraFormat,
            extraData: extraData
        });
        emit MessageCreated(messageId, encrypted, extraFormat);

        uint256 deliveryId = _createDelivery(messageId, msg.sender, receiver, round);
        emit DeliveryCreated(deliveryId, messageId, msg.sender, receiver, round, block.number, feeWei);
    }

    function getMessage(uint256 messageId) external view returns (Message memory) {
        if (messageId == 0 || messageId >= nextMessageId) revert MessageNotFound();
        return messages[messageId];
    }

    function getDeliveryById(uint256 deliveryId) external view returns (Delivery memory) {
        if (deliveryId == 0 || deliveryId >= nextDeliveryId) revert MessageNotFound();
        return deliveries[deliveryId];
    }

    function _processFee(address sender, address receiver, uint256 feeWei) internal {
        if (feeWei == 0) return;
        token.transferFrom(sender, address(this), feeWei);
        uint256 burnAmount = feeWei / 100;
        token.burn(burnAmount);
        token.transfer(receiver, feeWei - burnAmount);
    }

    function _createDelivery(
        uint256 messageId,
        address sender,
        address receiver,
        uint256 round
    ) internal returns (uint256 deliveryId) {
        deliveryId = nextDeliveryId++;
        deliveries[deliveryId] = Delivery({
            messageId: messageId,
            sender: sender,
            receiver: receiver,
            blockNumber: block.number
        });
        receiverRoundDeliveryIds[receiver][round].push(deliveryId);
        receiverRoundSenderDeliveryIds[receiver][round][sender].push(deliveryId);
    }

    function sendToMany(
        address[] calldata receivers,
        bytes[] calldata bodies,
        bool[] calldata encrypted,
        uint8[] calldata extraFormat,
        bytes[] calldata extraData
    ) external {
        uint256 n = receivers.length;
        if (n == 0) revert InvalidReceiver();
        if (n != bodies.length || n != encrypted.length || n != extraFormat.length || n != extraData.length) {
            revert ArraysLengthMismatch();
        }
        uint256 round = currentRound();
        address sender = msg.sender;
        for (uint256 i; i < n; i++) {
            address recv = receivers[i];
            if (recv == address(0)) revert InvalidReceiver();
            if (bodies[i].length + extraData[i].length > LOVE20ChatConstants.MAX_MESSAGE_SIZE) revert MessageTooLarge();
            if (blacklist[recv][sender]) revert SenderBlacklisted();
            uint256 feeWei = friends[recv][sender] ? 0 : (fee[recv] > 0 ? fee[recv] : getDefaultFee());
            _processFee(sender, recv, feeWei);
            uint256 messageId = nextMessageId++;
            messages[messageId] = Message({
                body: bodies[i],
                encrypted: encrypted[i],
                extraFormat: extraFormat[i],
                extraData: extraData[i]
            });
            emit MessageCreated(messageId, encrypted[i], extraFormat[i]);
            uint256 deliveryId = _createDelivery(messageId, sender, recv, round);
            emit DeliveryCreated(deliveryId, messageId, sender, recv, round, block.number, feeWei);
        }
    }

    function sendBroadcast(
        address[] calldata receivers,
        bytes calldata body,
        bool encrypted,
        uint8 extraFormat,
        bytes calldata extraData
    ) external {
        uint256 n = receivers.length;
        if (n == 0) revert InvalidReceiver();
        if (body.length + extraData.length > LOVE20ChatConstants.MAX_MESSAGE_SIZE) revert MessageTooLarge();

        address sender = msg.sender;
        uint256 round = currentRound();
        uint256 messageId = nextMessageId++;
        messages[messageId] = Message({
            body: body,
            encrypted: encrypted,
            extraFormat: extraFormat,
            extraData: extraData
        });
        emit MessageCreated(messageId, encrypted, extraFormat);

        for (uint256 i; i < n; i++) {
            address recv = receivers[i];
            if (recv == address(0)) revert InvalidReceiver();
            if (blacklist[recv][sender]) revert SenderBlacklisted();

            uint256 feeWei = friends[recv][sender] ? 0 : (fee[recv] > 0 ? fee[recv] : getDefaultFee());
            _processFee(sender, recv, feeWei);

            uint256 deliveryId = _createDelivery(messageId, sender, recv, round);
            emit DeliveryCreated(deliveryId, messageId, sender, recv, round, block.number, feeWei);
        }
    }

    function sendBroadcastByMessageId(address[] calldata receivers, uint256 messageId) external {
        if (messageId == 0 || messageId >= nextMessageId) revert MessageNotFound();
        Message storage m = messages[messageId];
        if (m.encrypted) revert InvalidMessageForRef();

        uint256 n = receivers.length;
        if (n == 0) revert InvalidReceiver();

        address sender = msg.sender;
        uint256 round = currentRound();
        for (uint256 i; i < n; i++) {
            address recv = receivers[i];
            if (recv == address(0)) revert InvalidReceiver();
            if (blacklist[recv][sender]) revert SenderBlacklisted();
            uint256 feeWei = friends[recv][sender] ? 0 : (fee[recv] > 0 ? fee[recv] : getDefaultFee());
            _processFee(sender, recv, feeWei);
            uint256 deliveryId = _createDelivery(messageId, sender, recv, round);
            emit DeliveryCreated(deliveryId, messageId, sender, recv, round, block.number, feeWei);
        }
    }
}
