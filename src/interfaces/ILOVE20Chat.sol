// SPDX-License-Identifier: MIT
pragma solidity =0.8.17;

import {IPhase} from "./IPhase.sol";

interface ILOVE20ChatErrors {
    error InvalidReceiver();
    error InvalidSender();
    error EmptyReceivers();
    error InvalidToken();
    error DeliveryNotFound();
    error MessageTooLarge();
    error InvalidPublicKey();
    error SenderBlacklisted();
    error InvalidMessageForRef();
    error MessageNotFound();
    error ArraysLengthMismatch();
    error Unauthorized();
    error InvalidDelegate();
}

interface ILOVE20ChatEvents {
    event MessageCreate(uint256 indexed messageId, bool encrypted, uint8 extraFormat);
    event DeliveryCreate(
        uint256 indexed deliveryId,
        uint256 messageId,
        address indexed sender,
        address indexed receiver,
        uint256 round,
        uint256 blockNumber,
        uint256 fee
    );
    event FeeSet(address indexed user, uint256 fee);
    event PublicKeySet(address indexed user, bytes publicKey);
    event FriendUpdate(address indexed user, address indexed addr, bool added);
    event BlacklistUpdate(address indexed user, address indexed addr, bool added);
    event DelegateSet(address indexed user, address delegate);
}

/**
 * @title ILOVE20Chat
 * @notice P2P chat protocol in LOVE20 ecosystem
 */
interface ILOVE20Chat is IPhase, ILOVE20ChatErrors, ILOVE20ChatEvents {
    struct Message {
        bytes body;
        bool encrypted;
        uint8 extraFormat;
        bytes extraData;
    }

    struct Delivery {
        uint256 messageId;
        address sender;
        address receiver;
        uint256 blockNumber;
    }

    // Constants (generated getters)
    function MAX_MESSAGE_SIZE() external view returns (uint256);
    function BURN_BPS() external view returns (uint256);

    // State
    function LOVE20_TOKEN_ADDRESS() external view returns (address);
    function fee(address receiver) external view returns (uint256);
    function publicKey(address receiver) external view returns (bytes memory);
    function delegate(address receiver) external view returns (address);

    // Config (account = whose config; caller = account or delegate[account])
    function setFee(address account, uint256 feeWei) external;
    function setPublicKey(address account, bytes calldata pubKey) external;
    function addFriends(address account, address[] calldata addrs) external;
    function removeFriends(address account, address[] calldata addrs) external;
    function addToBlacklist(address account, address[] calldata addrs) external;
    function removeFromBlacklist(address account, address[] calldata addrs) external;
    function setDelegate(address account, address delegate_) external;

    // View
    function getDefaultFee() external view returns (uint256);
    function getFee(address receiver) external view returns (uint256);
    function getPublicKey(address receiver) external view returns (bytes memory);
    function getDelegate(address receiver) external view returns (address);
    function isFriend(address receiver, address addr) external view returns (bool);
    function isBlacklisted(address receiver, address addr) external view returns (bool);
    function getFriendsCount(address receiver) external view returns (uint256);
    function getBlacklistCount(address receiver) external view returns (uint256);
    function getFriends(address receiver, uint256 offset, uint256 limit)
        external view returns (address[] memory addrs, bool hasMore);
    function getBlacklist(address receiver, uint256 offset, uint256 limit)
        external view returns (address[] memory addrs, bool hasMore);
    function getReceiverDeliveries(
        address receiver,
        uint256 round,
        uint256 offset,
        uint256 limit
    ) external view returns (Delivery[] memory result, bool hasMore);
    function getReceiverDeliveriesBySender(
        address receiver,
        uint256 round,
        address sender,
        uint256 offset,
        uint256 limit
    ) external view returns (Delivery[] memory result, bool hasMore);

    // Message & Delivery (sender = who sends; caller = sender or delegate[sender])
    function send(
        address sender,
        address receiver,
        bytes calldata body,
        bool encrypted,
        uint8 extraFormat,
        bytes calldata extraData
    ) external;
    function getMessage(uint256 messageId) external view returns (Message memory);
    function getDeliveryById(uint256 deliveryId) external view returns (Delivery memory);

    // Batch send
    function sendToMany(
        address sender,
        address[] calldata receivers,
        bytes[] calldata bodies,
        bool[] calldata encrypted,
        uint8[] calldata extraFormat,
        bytes[] calldata extraData
    ) external;
    function sendBroadcast(
        address sender,
        address[] calldata receivers,
        bytes calldata body,
        bool encrypted,
        uint8 extraFormat,
        bytes calldata extraData
    ) external;
    function sendBroadcastByMessageId(address sender, address[] calldata receivers, uint256 messageId) external;
}
