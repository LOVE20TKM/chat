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
}
