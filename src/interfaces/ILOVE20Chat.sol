// SPDX-License-Identifier: MIT
pragma solidity =0.8.17;

interface ILOVE20ChatErrors {
    error InvalidReceiver();
    error InvalidToken();
    error MessageTooLarge();
    error InvalidPublicKey();
    error SenderBlacklisted();
    error InvalidMessageForRef();
    error MessageNotFound();
    error ArraysLengthMismatch();
    error Unauthorized();
}

interface ILOVE20ChatEvents {
    event MessageCreated(uint256 indexed messageId, bool encrypted, uint8 extraFormat);
    event DeliveryCreated(
        uint256 indexed deliveryId,
        uint256 messageId,
        address sender,
        address indexed receiver,
        uint256 round,
        uint256 blockNumber,
        uint256 fee
    );
    event FeeSet(address indexed user, uint256 fee);
    event PublicKeySet(address indexed user, bytes publicKey);
    event FriendsAdded(address indexed user, address[] friends);
    event FriendsRemoved(address indexed user, address[] friends);
    event BlacklistAdded(address indexed user, address[] addrs);
    event BlacklistRemoved(address indexed user, address[] addrs);
    event DelegateSet(address indexed user, address delegate);
}

/**
 * @title ILOVE20Chat
 * @notice P2P chat protocol in LOVE20 ecosystem
 */
interface ILOVE20Chat is ILOVE20ChatErrors, ILOVE20ChatEvents {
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

}
