# LOVE20 P2P Chat Protocol Design

## 1. Overview

On-chain point-to-point chat protocol in the LOVE20 ecosystem. Messages are fully stored on-chain. LOVE20Chat inherits Phase; uses a single LOVE20 token for message fees; immutable once deployed.

### Core Entities

- **Sender**: Address initiating a message
- **Receiver**: Address receiving a message
- **Message**: Content only (body, encrypted, extraFormat, extraData)
- **Delivery**: Routing record (messageId, sender, blockNumber) — created per send

### Key Rules

- Receiver configures: fee, friends, blacklist, publicKey
- Friend → no fee; blacklisted → cannot send
- Default fee (when fee=0): `(maxSupply - totalSupply) * 1e18 / maxSupply` (wei)
- Fee split: 1% burn, 99% to receiver
- Contract is immutable

---

## 2. Receiver Configuration

| Config | Type | Default | Description |
|--------|------|---------|-------------|
| fee | uint256 | 0 | LOVE20 amount (wei). 0 = use default formula |
| publicKey | bytes | empty | secp256k1 uncompressed, 65 bytes. Empty = no encryption expected |
| friends | address[] | [] | Batch add/remove, no limit |
| blacklist | address[] | [] | Batch add/remove, no limit |

### Fee Formula (fee=0)

```
feeWei = (token.maxSupply() - token.totalSupply()) * 1e18 / token.maxSupply()
```

### Methods

- `setFee(uint256)`, `setPublicKey(bytes)` — length must be 0 or 65
- `addFriends(address[])`, `removeFriends(address[])`
- `addToBlacklist(address[])`, `removeFromBlacklist(address[])`

---

## 3. Message & Delivery

### Message (content only)

| Field | Type | Description |
|-------|------|-------------|
| body | bytes | Plaintext or ciphertext |
| encrypted | bool | Whether body is encrypted |
| extraFormat | uint8 | How to parse extraData |
| extraData | bytes | Extended data |

**Constraint**: `body.length + extraData.length <= 32_768`

### Delivery

| Field | Type | Description |
|-------|------|-------------|
| messageId | uint256 | Reference to Message |
| sender | address | Sender address |
| blockNumber | uint256 | Block when sent |

No round (derive via `roundByBlockNumber(blockNumber)`). No receivers (receiver is index key).

### Indexing

- `receiverRoundDeliveryIds[receiver][round]` — all deliveries to receiver in round
- `receiverRoundSenderDeliveryIds[receiver][round][sender]` — secondary index

Both updated on send.

---

## 4. Send Modes

### 4.1 send(receiver, body, encrypted, extraFormat, extraData)

1v1, creates new Message + Delivery.

### 4.2 sendToMany(receivers[], bodies[], encrypted, extraFormat, extraData)

1vN different. `receivers.length == bodies.length`. N new Messages, N Deliveries.

### 4.3 sendBroadcast(receivers[], body, encrypted, extraFormat, extraData)

1vN same. One new Message, N Deliveries (one per receiver, sharing messageId/sender/blockNumber). Each receiver indexed.

### 4.4 sendByRef(messageId, receivers[])

Reuse existing plaintext Message (encrypted must be false). Only creates Deliveries. No new content storage.

---

## 5. Send Flow

1. Validate: receiver ≠ 0; body+extraData ≤ 32KB; if receiver has publicKey, length==65
2. Blacklist: revert if sender in receiver's blacklist
3. Fee: friend → 0; else fee from config or default formula
4. Transfer & split: transferFrom(sender, this, fee); burn(1%); transfer(receiver, 99%)
5. Store: Message (if new), Delivery; update both indexes per receiver
6. Emit event

Round = `currentRound()` at send time.

---

## 6. Interfaces

### Constructor

```solidity
constructor(
    address token_,
    uint256 originBlocks_,
    uint256 phaseBlocks_
)
```

Inherits Phase(originBlocks_, phaseBlocks_).

### Config

- `setFee(uint256 feeWei)`
- `setPublicKey(bytes calldata pubKey)`
- `addFriends(address[] calldata)`
- `removeFriends(address[] calldata)`
- `addToBlacklist(address[] calldata)`
- `removeFromBlacklist(address[] calldata)`

### Send

- `send(address receiver, bytes calldata body, bool encrypted, uint8 extraFormat, bytes calldata extraData)`
- `sendToMany(address[] calldata receivers, bytes[] calldata bodies, bool encrypted, uint8 extraFormat, bytes calldata extraData)`
- `sendBroadcast(address[] calldata receivers, bytes calldata body, bool encrypted, uint8 extraFormat, bytes calldata extraData)`
- `sendByRef(uint256 messageId, address[] calldata receivers)`

### View

- `getMessage(uint256 messageId)` → Message
- `getDeliveryById(uint256 deliveryId)` → Delivery
- `getReceiverDeliveries(address receiver, uint256 round, address sender, uint256 offset, uint256 limit)` → (Delivery[] memory, bool hasMore)

### Events (KV style)

- `MessageCreated(messageId, encrypted, extraFormat)`
- `DeliveryCreated(deliveryId, messageId, sender, receiver, round, blockNumber, fee)`
- `ConfigUpdated(address indexed user, key, value)` or per-config events

---

## 7. Edge Cases

- maxSupply == totalSupply → default fee = 0
- sendByRef: messageId must exist, message.encrypted must be false
- Empty receivers[] in sendBroadcast/sendByRef → revert
- publicKey: set to empty bytes to clear

---

## 8. Dependencies

- ILOVE20Token (maxSupply, totalSupply, transferFrom, transfer, burn)
- Phase (inherited)
