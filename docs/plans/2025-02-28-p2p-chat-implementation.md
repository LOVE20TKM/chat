# LOVE20 P2P Chat Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Implement the LOVE20 P2P chat protocol as defined in `docs/plans/2025-02-28-p2p-chat-design.md`.

**Architecture:** LOVE20Chat inherits Phase for round alignment. Message (content) and Delivery (routing) stored separately. Receiver config: fee, publicKey, friends, blacklist. Dual index: receiverRoundDeliveryIds + receiverRoundSenderDeliveryIds.

**Tech Stack:** Solidity 0.8.17, Foundry, OpenZeppelin (IERC20), ILOVE20Token, IPhase.

**Reference:** Design doc `docs/plans/2025-02-28-p2p-chat-design.md`

---

## Task 1: Interfaces & constants

**Files:**
- Create: `src/interfaces/ILOVE20Chat.sol`
- Modify: `src/interfaces/ILOVE20Token.sol` (if needed for chat-specific errors)

**Step 1:** Create `ILOVE20Chat.sol` with:
- `struct Message { bytes body; bool encrypted; uint8 extraFormat; bytes extraData; }`
- `struct Delivery { uint256 messageId; address sender; uint256 blockNumber; }`
- `uint256 constant MAX_MESSAGE_SIZE = 32_768;`
- `uint256 constant BURN_BPS = 100;` // 1%
- `uint256 constant RECEIVER_BPS = 9900;` // 99%
- Errors: `InvalidReceiver`, `MessageTooLarge`, `InvalidPublicKey`, `SenderBlacklisted`, `InvalidMessageForRef`
- Events (KV style): `MessageCreated`, `DeliveryCreated`, `FeeSet`, `PublicKeySet`, `FriendsAdded`, etc.

**Step 2:** Add errors to interface (or separate ILOVE20ChatErrors)

**Step 3:** Commit

```bash
git add src/interfaces/ILOVE20Chat.sol
git commit -m "feat(chat): add ILOVE20Chat interface and constants"
```

---

## Task 2: LOVE20Chat contract skeleton

**Files:**
- Modify: `src/LOVE20Chat.sol`
- Test: `test/LOVE20Chat.t.sol`

**Step 1:** Write failing test `testConstructorStoresTokenAndPhase`

```solidity
function testConstructorStoresTokenAndPhase() public {
    LOVE20Chat c = new LOVE20Chat(address(token), 0, 30126);
    assertEq(address(c.token()), address(token));
    assertEq(c.originBlocks(), 0);
    assertEq(c.phaseBlocks(), 30126);
}
```

**Step 2:** Run `forge test -v` → FAIL (no token(), wrong constructor)

**Step 3:** Implement LOVE20Chat extending Phase: constructor(token_, originBlocks_, phaseBlocks_), Phase(originBlocks_, phaseBlocks_), store token, add token() view.

**Step 4:** Run `forge test -v` → PASS

**Step 5:** Commit

```bash
git add src/LOVE20Chat.sol test/LOVE20Chat.t.sol
git commit -m "feat(chat): LOVE20Chat extends Phase, constructor"
```

---

## Task 3: Receiver config storage & setters

**Files:**
- Modify: `src/LOVE20Chat.sol`
- Test: `test/LOVE20Chat.t.sol`

**Step 1:** Write failing tests for setFee, setPublicKey, addFriends, removeFriends, addToBlacklist, removeFromBlacklist

**Step 2:** Implement storage: `mapping(address => uint256) fee`, `mapping(address => bytes) publicKey`, `mapping(address => mapping(address => bool)) friends`, `mapping(address => mapping(address => bool)) blacklist`

**Step 3:** Implement setters with validation (publicKey 0 or 65), emit events

**Step 4:** Run tests → PASS, commit

---

## Task 4: Message & Delivery storage + send (1v1)

**Files:**
- Modify: `src/LOVE20Chat.sol`
- Test: `test/LOVE20Chat.t.sol`

**Step 1:** Write failing test for send() - 1v1, no fee (friend), message stored

**Step 2:** Implement: nextMessageId, nextDeliveryId, messages, deliveries, receiverRoundDeliveryIds, receiverRoundSenderDeliveryIds

**Step 3:** Implement send() - validate, check blacklist, fee (friend=0), transfer+burn+receiver, create Message+Delivery, update indexes, emit

**Step 4:** Run tests → PASS, commit

---

## Task 5: Fee logic (default formula, burn 1%, 99% receiver)

**Files:**
- Modify: `src/LOVE20Chat.sol`
- Test: `test/LOVE20Chat.t.sol`

**Step 1:** Write test: non-friend sends, fee from config; fee=0 uses default formula; burn 1%, 99% to receiver

**Step 2:** Implement _computeFee(), handle transferFrom, burn, transfer

**Step 3:** Run tests → PASS, commit

---

## Task 6: sendToMany, sendBroadcast

**Files:**
- Modify: `src/LOVE20Chat.sol`
- Test: `test/LOVE20Chat.t.sol`

**Step 1:** Write tests for sendToMany (different bodies) and sendBroadcast (same body, N receivers)

**Step 2:** Implement both methods

**Step 3:** Run tests → PASS, commit

---

## Task 7: sendByRef

**Files:**
- Modify: `src/LOVE20Chat.sol`
- Test: `test/LOVE20Chat.t.sol`

**Step 1:** Write test: sendByRef reuses messageId, no new content, only new deliveries; revert if encrypted

**Step 2:** Implement sendByRef

**Step 3:** Run tests → PASS, commit

---

## Task 8: View functions (getMessage, getDeliveryById, getReceiverDeliveries)

**Files:**
- Modify: `src/LOVE20Chat.sol`
- Test: `test/LOVE20Chat.t.sol`

**Step 1:** Write tests for getMessage, getDeliveryById, getReceiverDeliveries (pagination, sender filter)

**Step 2:** Implement all view functions

**Step 3:** Run tests → PASS, commit

---

## Task 9: Edge cases & integration tests

**Files:**
- Modify: `test/LOVE20Chat.t.sol`

**Step 1:** Add tests: blacklist revert, body+extraData > 32KB revert, publicKey length validation, maxSupply==totalSupply fee=0

**Step 2:** Run full suite → PASS, commit

---

## Execution Options

**Plan complete and saved to `docs/plans/2025-02-28-p2p-chat-implementation.md`.**

Two execution options:

1. **Subagent-Driven (this session)** — Dispatch fresh subagent per task, review between tasks, fast iteration

2. **Parallel Session (separate)** — Open new session with executing-plans, batch execution with checkpoints

**Which approach?**
