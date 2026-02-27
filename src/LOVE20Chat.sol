// SPDX-License-Identifier: MIT
pragma solidity =0.8.17;

import {Phase} from "./Phase.sol";
import {ILOVE20Token} from "./interfaces/ILOVE20Token.sol";
import {ILOVE20Chat} from "./interfaces/ILOVE20Chat.sol";
import {
    EnumerableSet
} from "@openzeppelin/contracts/utils/structs/EnumerableSet.sol";

/**
 * @title LOVE20Chat
 * @notice P2P chat-on-chain in LOVE20 ecosystem
 */
contract LOVE20Chat is Phase, ILOVE20Chat {
    using EnumerableSet for EnumerableSet.AddressSet;

    uint256 public constant MAX_MESSAGE_SIZE = 32_768;
    uint256 public constant BURN_BPS = 100; // 1%

    ILOVE20Token internal immutable _love20Token;

    function LOVE20_TOKEN_ADDRESS() external view returns (address) {
        return address(_love20Token);
    }

    mapping(address => uint256) public fee;
    mapping(address => bytes) public publicKey;
    mapping(address => EnumerableSet.AddressSet) internal _friendsSet;
    mapping(address => EnumerableSet.AddressSet) internal _blacklistSet;
    mapping(address => address) public delegate;

    uint256 internal _nextMessageId = 1;
    uint256 internal _nextDeliveryId = 1;
    mapping(uint256 => Message) internal _messages;
    mapping(uint256 => Delivery) internal _deliveries;
    mapping(address => mapping(uint256 => uint256[]))
        internal _receiverRoundDeliveryIds;
    mapping(address => mapping(uint256 => mapping(address => uint256[])))
        internal _receiverRoundSenderDeliveryIds;

    constructor(
        address token_,
        uint256 originBlocks_,
        uint256 phaseBlocks_
    ) Phase(originBlocks_, phaseBlocks_) {
        if (token_ == address(0)) revert InvalidToken();
        _love20Token = ILOVE20Token(token_);
    }

    function _requireAuth(address receiver) internal view {
        if (msg.sender != receiver && msg.sender != delegate[receiver])
            revert Unauthorized();
    }

    function setFee(address account, uint256 feeWei) external {
        if (account == address(0)) revert InvalidReceiver();
        _requireAuth(account);
        fee[account] = feeWei;
        emit FeeSet({user: account, fee: feeWei});
    }

    function setPublicKey(address account, bytes calldata pubKey) external {
        if (account == address(0)) revert InvalidReceiver();
        _requireAuth(account);
        if (pubKey.length != 0 && pubKey.length != 65)
            revert InvalidPublicKey();
        publicKey[account] = pubKey;
        emit PublicKeySet({user: account, publicKey: pubKey});
    }

    function addFriends(address account, address[] calldata addrs) external {
        if (account == address(0)) revert InvalidReceiver();
        _requireAuth(account);
        _addFriends(account, addrs);
    }

    function _addFriends(address receiver, address[] calldata addrs) internal {
        if (addrs.length == 0) return;
        for (uint256 i; i < addrs.length; i++) {
            address a = addrs[i];
            if (a == address(0)) revert InvalidReceiver();
            if (_blacklistSet[receiver].contains(a)) {
                _blacklistSet[receiver].remove(a);
                emit BlacklistUpdate({user: receiver, addr: a, added: false});
            }
            if (_friendsSet[receiver].add(a)) {
                emit FriendUpdate({user: receiver, addr: a, added: true});
            }
        }
    }

    function removeFriends(address account, address[] calldata addrs) external {
        if (account == address(0)) revert InvalidReceiver();
        _requireAuth(account);
        _removeFriends(account, addrs);
    }

    function _removeFriends(
        address receiver,
        address[] calldata addrs
    ) internal {
        if (addrs.length == 0) return;
        for (uint256 i; i < addrs.length; i++) {
            address a = addrs[i];
            if (a == address(0)) continue;
            if (_friendsSet[receiver].remove(a)) {
                emit FriendUpdate({user: receiver, addr: a, added: false});
            }
        }
    }

    function addToBlacklist(
        address account,
        address[] calldata addrs
    ) external {
        if (account == address(0)) revert InvalidReceiver();
        _requireAuth(account);
        _addToBlacklist(account, addrs);
    }

    function _addToBlacklist(
        address receiver,
        address[] calldata addrs
    ) internal {
        if (addrs.length == 0) return;
        for (uint256 i; i < addrs.length; i++) {
            address a = addrs[i];
            if (a == address(0)) revert InvalidReceiver();
            if (_friendsSet[receiver].contains(a)) {
                _friendsSet[receiver].remove(a);
                emit FriendUpdate({user: receiver, addr: a, added: false});
            }
            if (_blacklistSet[receiver].add(a)) {
                emit BlacklistUpdate({user: receiver, addr: a, added: true});
            }
        }
    }

    function removeFromBlacklist(
        address account,
        address[] calldata addrs
    ) external {
        if (account == address(0)) revert InvalidReceiver();
        _requireAuth(account);
        _removeFromBlacklist(account, addrs);
    }

    function _removeFromBlacklist(
        address receiver,
        address[] calldata addrs
    ) internal {
        if (addrs.length == 0) return;
        for (uint256 i; i < addrs.length; i++) {
            address a = addrs[i];
            if (a == address(0)) continue;
            if (_blacklistSet[receiver].remove(a)) {
                emit BlacklistUpdate({user: receiver, addr: a, added: false});
            }
        }
    }

    function setDelegate(address account, address delegate_) external {
        if (account == address(0)) revert InvalidReceiver();
        if (delegate_ == account) revert InvalidDelegate();
        _requireAuth(account);
        delegate[account] = delegate_;
        emit DelegateSet({user: account, delegate: delegate_});
    }

    /// @dev (max - totalSupply) * 1e18 / max, in wei. Returns 0 if maxSupply=0.
    function getDefaultFee() public view returns (uint256) {
        uint256 max = _love20Token.maxSupply();
        if (max == 0) return 0;
        return ((max - _love20Token.totalSupply()) * 1e18) / max;
    }

    function getFee(address receiver) external view returns (uint256) {
        uint256 f = fee[receiver];
        return f > 0 ? f : getDefaultFee();
    }

    function getPublicKey(
        address receiver
    ) external view returns (bytes memory) {
        return publicKey[receiver];
    }

    function getDelegate(address receiver) external view returns (address) {
        return delegate[receiver];
    }

    function isFriend(
        address receiver,
        address addr
    ) external view returns (bool) {
        return _friendsSet[receiver].contains(addr);
    }

    function isBlacklisted(
        address receiver,
        address addr
    ) external view returns (bool) {
        return _blacklistSet[receiver].contains(addr);
    }

    function getFriendsCount(address receiver) external view returns (uint256) {
        return _friendsSet[receiver].length();
    }

    function getBlacklistCount(
        address receiver
    ) external view returns (uint256) {
        return _blacklistSet[receiver].length();
    }

    function _getPagedFromSet(
        EnumerableSet.AddressSet storage set,
        uint256 offset,
        uint256 limit
    ) internal view returns (address[] memory addrs, bool hasMore) {
        uint256 total = set.length();
        if (offset >= total || limit == 0) return (new address[](0), false);
        uint256 end = offset + limit;
        if (end > total) end = total;
        uint256 n = end - offset;
        addrs = new address[](n);
        for (uint256 i; i < n; i++) addrs[i] = set.at(offset + i);
        hasMore = end < total;
    }

    function getFriends(
        address receiver,
        uint256 offset,
        uint256 limit
    ) external view returns (address[] memory addrs, bool hasMore) {
        return _getPagedFromSet(_friendsSet[receiver], offset, limit);
    }

    function getBlacklist(
        address receiver,
        uint256 offset,
        uint256 limit
    ) external view returns (address[] memory addrs, bool hasMore) {
        return _getPagedFromSet(_blacklistSet[receiver], offset, limit);
    }

    function getReceiverDeliveries(
        address receiver,
        uint256 round,
        uint256 offset,
        uint256 limit
    ) external view returns (Delivery[] memory result, bool hasMore) {
        return
            _getReceiverDeliveries(receiver, round, address(0), offset, limit);
    }

    function getReceiverDeliveriesBySender(
        address receiver,
        uint256 round,
        address sender,
        uint256 offset,
        uint256 limit
    ) external view returns (Delivery[] memory result, bool hasMore) {
        if (sender == address(0)) revert InvalidSender();
        return _getReceiverDeliveries(receiver, round, sender, offset, limit);
    }

    /// @dev sender=0: all in round (internal only); sender!=0: filter by sender
    function _getReceiverDeliveries(
        address receiver,
        uint256 round,
        address sender,
        uint256 offset,
        uint256 limit
    ) internal view returns (Delivery[] memory result, bool hasMore) {
        uint256 total;
        if (sender == address(0)) {
            total = _receiverRoundDeliveryIds[receiver][round].length;
        } else {
            total = _receiverRoundSenderDeliveryIds[receiver][round][sender]
                .length;
        }
        if (offset >= total || limit == 0) return (new Delivery[](0), false);
        uint256 end = offset + limit;
        if (end > total) end = total;
        uint256 n = end - offset;
        result = new Delivery[](n);
        for (uint256 i; i < n; i++) {
            uint256 id = sender == address(0)
                ? _receiverRoundDeliveryIds[receiver][round][offset + i]
                : _receiverRoundSenderDeliveryIds[receiver][round][sender][
                    offset + i
                ];
            result[i] = _deliveries[id];
        }
        hasMore = end < total;
    }

    /// @notice Send 1v1 message. Only sender or delegate may call.
    function send(
        address sender,
        address receiver,
        bytes calldata body,
        bool encrypted,
        uint8 extraFormat,
        bytes calldata extraData
    ) external {
        if (sender == address(0)) revert InvalidSender();
        if (receiver == address(0)) revert InvalidReceiver();
        _requireAuth(sender);
        if (body.length + extraData.length > MAX_MESSAGE_SIZE)
            revert MessageTooLarge();
        if (_blacklistSet[receiver].contains(sender))
            revert SenderBlacklisted();
        uint256 feeWei = _feeFor(sender, receiver);
        _processFee(sender, receiver, feeWei);

        uint256 round = currentRound();
        uint256 messageId = _nextMessageId++;
        _messages[messageId] = _message(body, encrypted, extraFormat, extraData);
        emit MessageCreate({
            messageId: messageId,
            encrypted: encrypted,
            extraFormat: extraFormat
        });

        uint256 deliveryId = _createDelivery(
            messageId,
            sender,
            receiver,
            round
        );
        emit DeliveryCreate({
            deliveryId: deliveryId,
            messageId: messageId,
            sender: sender,
            receiver: receiver,
            round: round,
            blockNumber: block.number,
            fee: feeWei
        });
    }

    function getMessage(
        uint256 messageId
    ) external view returns (Message memory) {
        if (messageId == 0 || messageId >= _nextMessageId)
            revert MessageNotFound();
        return _messages[messageId];
    }

    function getDeliveryById(
        uint256 deliveryId
    ) external view returns (Delivery memory) {
        if (deliveryId == 0 || deliveryId >= _nextDeliveryId)
            revert DeliveryNotFound();
        return _deliveries[deliveryId];
    }

    /// @dev Fee for sender→receiver: 0 if friend, else configured or default formula
    function _feeFor(
        address sender,
        address receiver
    ) internal view returns (uint256) {
        return
            _friendsSet[receiver].contains(sender)
                ? 0
                : (fee[receiver] > 0 ? fee[receiver] : getDefaultFee());
    }

    /// @dev Assumes ILOVE20Token is standard ERC20 with no callbacks (low reentrancy risk per design 9.3)
    function _processFee(
        address sender,
        address receiver,
        uint256 feeWei
    ) internal {
        if (feeWei == 0) return;
        _love20Token.transferFrom(sender, address(this), feeWei);
        uint256 burnAmount = (feeWei * BURN_BPS) / 10_000;
        _love20Token.burn(burnAmount);
        _love20Token.transfer(receiver, feeWei - burnAmount);
    }

    function _createDelivery(
        uint256 messageId,
        address sender,
        address receiver,
        uint256 round
    ) internal returns (uint256 deliveryId) {
        deliveryId = _nextDeliveryId++;
        _deliveries[deliveryId] = Delivery({
            messageId: messageId,
            sender: sender,
            receiver: receiver,
            blockNumber: block.number
        });
        _receiverRoundDeliveryIds[receiver][round].push(deliveryId);
        _receiverRoundSenderDeliveryIds[receiver][round][sender].push(
            deliveryId
        );
    }

    function _message(
        bytes calldata body,
        bool encrypted,
        uint8 extraFormat,
        bytes calldata extraData
    ) internal pure returns (Message memory m) {
        m.body = body;
        m.encrypted = encrypted;
        m.extraFormat = extraFormat;
        m.extraData = extraData;
    }

    /// @dev Create message + delivery for one receiver (sendToMany loop)
    function _sendToOne(
        address sender,
        address recv,
        uint256 round,
        bytes calldata body,
        bool encrypted,
        uint8 extraFormat,
        bytes calldata extraData
    ) internal returns (uint256 messageId) {
        uint256 feeWei = _feeFor(sender, recv);
        _processFee(sender, recv, feeWei);
        messageId = _nextMessageId++;
        _messages[messageId] = _message(body, encrypted, extraFormat, extraData);
        emit MessageCreate({
            messageId: messageId,
            encrypted: encrypted,
            extraFormat: extraFormat
        });
        uint256 deliveryId = _createDelivery(messageId, sender, recv, round);
        emit DeliveryCreate({
            deliveryId: deliveryId,
            messageId: messageId,
            sender: sender,
            receiver: recv,
            round: round,
            blockNumber: block.number,
            fee: feeWei
        });
    }

    /// @dev Create delivery for existing message (sendBroadcast/sendBroadcastByMessageId loop)
    function _deliverToReceiver(
        uint256 messageId,
        address sender,
        address recv,
        uint256 round
    ) internal {
        uint256 feeWei = _feeFor(sender, recv);
        _processFee(sender, recv, feeWei);
        uint256 deliveryId = _createDelivery(messageId, sender, recv, round);
        emit DeliveryCreate({
            deliveryId: deliveryId,
            messageId: messageId,
            sender: sender,
            receiver: recv,
            round: round,
            blockNumber: block.number,
            fee: feeWei
        });
    }

    /// @notice Send 1vN different content. Only sender or delegate may call.
    function sendToMany(
        address sender,
        address[] calldata receivers,
        bytes[] calldata bodies,
        bool[] calldata encrypted,
        uint8[] calldata extraFormat,
        bytes[] calldata extraData
    ) external {
        if (sender == address(0)) revert InvalidSender();
        _requireAuth(sender);
        uint256 n = receivers.length;
        if (n == 0) revert EmptyReceivers();
        if (
            n != bodies.length ||
            n != encrypted.length ||
            n != extraFormat.length ||
            n != extraData.length
        ) {
            revert ArraysLengthMismatch();
        }
        uint256 round = currentRound();
        for (uint256 i; i < n; i++) {
            address recv = receivers[i];
            if (recv == address(0)) revert InvalidReceiver();
            if (bodies[i].length + extraData[i].length > MAX_MESSAGE_SIZE)
                revert MessageTooLarge();
            if (_blacklistSet[recv].contains(sender))
                revert SenderBlacklisted();
            _sendToOne(
                sender,
                recv,
                round,
                bodies[i],
                encrypted[i],
                extraFormat[i],
                extraData[i]
            );
        }
    }

    /// @notice Send 1vN same content. Only sender or delegate may call.
    function sendBroadcast(
        address sender,
        address[] calldata receivers,
        bytes calldata body,
        bool encrypted,
        uint8 extraFormat,
        bytes calldata extraData
    ) external {
        if (sender == address(0)) revert InvalidSender();
        _requireAuth(sender);
        uint256 n = receivers.length;
        if (n == 0) revert EmptyReceivers();
        if (body.length + extraData.length > MAX_MESSAGE_SIZE)
            revert MessageTooLarge();
        uint256 round = currentRound();
        uint256 messageId = _nextMessageId++;
        _messages[messageId] = _message(body, encrypted, extraFormat, extraData);
        emit MessageCreate({
            messageId: messageId,
            encrypted: encrypted,
            extraFormat: extraFormat
        });

        for (uint256 i; i < n; i++) {
            address recv = receivers[i];
            if (recv == address(0)) revert InvalidReceiver();
            if (_blacklistSet[recv].contains(sender))
                revert SenderBlacklisted();
            _deliverToReceiver(messageId, sender, recv, round);
        }
    }

    /// @notice Re-broadcast an existing plaintext message to more receivers. Only sender or delegate may call.
    /// @param receivers Target addresses
    /// @param messageId Existing message ID (must be plaintext, i.e. encrypted=false)
    function sendBroadcastByMessageId(
        address sender,
        address[] calldata receivers,
        uint256 messageId
    ) external {
        if (sender == address(0)) revert InvalidSender();
        _requireAuth(sender);
        if (messageId == 0 || messageId >= _nextMessageId)
            revert MessageNotFound();
        Message storage m = _messages[messageId];
        if (m.encrypted) revert InvalidMessageForRef();

        uint256 n = receivers.length;
        if (n == 0) revert EmptyReceivers();
        uint256 round = currentRound();
        for (uint256 i; i < n; i++) {
            address recv = receivers[i];
            if (recv == address(0)) revert InvalidReceiver();
            if (_blacklistSet[recv].contains(sender))
                revert SenderBlacklisted();
            _deliverToReceiver(messageId, sender, recv, round);
        }
    }
}
