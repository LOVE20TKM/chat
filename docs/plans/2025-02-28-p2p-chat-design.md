# LOVE20 P2P 聊天协议设计

## 1. 概述

LOVE20 生态内的链上点对点聊天协议。消息全部存储于链上。LOVE20Chat 继承 Phase；使用单一代币 LOVE20 收取消息费；部署后不可升级。

### 核心实体

- **发送方 (Sender)**：发起消息的地址
- **接收方 (Receiver)**：接收消息的地址
- **消息 (Message)**：仅存内容（body、encrypted、extraFormat、extraData）
- **投递 (Delivery)**：路由记录（messageId、sender、blockNumber）——每次发送创建

### 核心规则

- 接收方配置：fee、friends、blacklist、publicKey
- 好友 → 免费用；黑名单 → 禁止发送
- 默认费用（fee=0 时）：`(maxSupply - totalSupply) * 1e18 / maxSupply`（wei）
- 费用分配：1% 销毁，99% 归接收方
- 合约不可升级

---

## 2. 接收方配置

| 配置项 | 类型 | 默认 | 说明 |
|--------|------|------|------|
| fee | uint256 | 0 | LOVE20 数量（wei）。0 = 使用默认公式 |
| publicKey | bytes | 空 | secp256k1 非压缩，65 字节。空 = 不要求加密 |
| friends | address[] | [] | 批量增删，无上限 |
| blacklist | address[] | [] | 批量增删，无上限 |
| delegate | address | — | 单一代理地址，可代为设置上述配置。address(0) 表示无代理 |

### 默认费用公式（fee=0）

```
feeWei = (token.maxSupply() - token.totalSupply()) * 1e18 / token.maxSupply()
```

### 方法

- `setFee(uint256)`、`setPublicKey(bytes)` — publicKey 长度须为 0 或 65
- `addFriends(address[])`、`removeFriends(address[])` — addFriends 时若地址在黑名单则自动 removeFromBlacklist
- `addToBlacklist(address[])`、`removeFromBlacklist(address[])` — addToBlacklist 时若地址在好友列表则自动 removeFriends
- `setDelegate(address delegate)` — delegate 非零为设置代理，address(0) 为清除代理

**代理代设**：`addFriendsFor(receiver, address[])`、`removeFriendsFor(receiver, address[])`、`addToBlacklistFor(receiver, address[])`、`removeFromBlacklistFor(receiver, address[])`、`setFeeFor(receiver, uint256)`、`setPublicKeyFor(receiver, bytes)`。调用者须为 receiver 或其 delegate。

---

## 3. Message 与 Delivery

### Message（仅内容）

| 字段 | 类型 | 说明 |
|------|------|------|
| body | bytes | 明文或密文 |
| encrypted | bool | body 是否加密 |
| extraFormat | uint8 | 如何解析 extraData |
| extraData | bytes | 扩展数据 |

**约束**：`body.length + extraData.length <= 32_768`

Message/Delivery ID 从 1 起始。

### Delivery

| 字段 | 类型 | 说明 |
|------|------|------|
| messageId | uint256 | 指向 Message |
| sender | address | 发送方地址 |
| blockNumber | uint256 | 发送时的区块号 |

不含 round（可通过 `roundByBlockNumber(blockNumber)` 推导）。不含 receivers（receiver 为索引键）。

### 索引

- `receiverRoundDeliveryIds[receiver][round]` — 该接收方在该轮的所有 delivery
- `receiverRoundSenderDeliveryIds[receiver][round][sender]` — 二级索引

发送时同时更新两处索引。

---

## 4. 发送模式

### 4.1 send(receiver, body, encrypted, extraFormat, extraData)

1v1，新建 Message + Delivery。

### 4.2 sendToMany(receivers[], bodies[], encrypted[], extraFormat[], extraData[])

1vN 不同内容。`receivers.length == bodies.length == encrypted.length == extraFormat.length == extraData.length`。每条消息可有独立的 encrypted、extraFormat、extraData。N 条新 Message，N 个 Delivery。

### 4.3 sendBroadcast(receivers[], body, encrypted, extraFormat, extraData)

1vN 相同内容。一条新 Message，N 个 Delivery（每个 receiver 一个，共享 messageId/sender/blockNumber）。每个 receiver 都被索引。

### 4.4 sendBroadcastByMessageId(receivers[], messageId)

复用已有明文 Message（encrypted 须为 false）。仅创建 Delivery，不新增内容存储。

---

## 5. 发送流程

1. 校验：receiver ≠ 0；body+extraData ≤ 32KB（publicKey 长度由 setPublicKey 保证为 0 或 65，发送时无需重复校验）
2. 黑名单：若 sender 在 receiver 的黑名单中则 revert
3. 费用：好友 → 0；否则从配置或默认公式取 fee
4. 转账与分配：实际 fee > 0 时 transferFrom(sender, this, fee)、burnAmount = fee / 100、transfer(receiver, fee - burnAmount)，避免尾数滞留；fee = 0 时跳过。注：配置 fee=0 表示使用默认定价公式，非免费用。
5. 存储：Message（若新建）、Delivery；按 receiver 更新两处索引
6. 发出事件

round = 发送时的 `currentRound()`。

---

## 6. 接口

### 构造函数

```solidity
constructor(
    address token_,
    uint256 originBlocks_,
    uint256 phaseBlocks_
)
```

继承 Phase(originBlocks_, phaseBlocks_)。

### 配置

- `setFee(uint256 feeWei)` / `setFeeFor(address receiver, uint256 feeWei)`
- `setPublicKey(bytes calldata pubKey)` / `setPublicKeyFor(address receiver, bytes calldata pubKey)`
- `addFriends(address[] calldata)` / `addFriendsFor(address receiver, address[] calldata)`
- `removeFriends(address[] calldata)` / `removeFriendsFor(address receiver, address[] calldata)`
- `addToBlacklist(address[] calldata)` / `addToBlacklistFor(address receiver, address[] calldata)`
- `removeFromBlacklist(address[] calldata)` / `removeFromBlacklistFor(address receiver, address[] calldata)`
- `setDelegate(address delegate)` — 非零为设置代理，address(0) 为清除（仅作用于 msg.sender）

### 发送

- `send(address receiver, bytes calldata body, bool encrypted, uint8 extraFormat, bytes calldata extraData)`
- `sendToMany(address[] calldata receivers, bytes[] calldata bodies, bool[] calldata encrypted, uint8[] calldata extraFormat, bytes[] calldata extraData)`
- `sendBroadcast(address[] calldata receivers, bytes calldata body, bool encrypted, uint8 extraFormat, bytes calldata extraData)`
- `sendBroadcastByMessageId(address[] calldata receivers, uint256 messageId)`

### View

- `getDefaultFee()` → uint256（当前默认定价：(maxSupply - totalSupply) * 1e18 / maxSupply）
- `getFee(address receiver)` → uint256（该接收方对非好友的 fee，即配置或默认定价，便于发送方 approve；不区分具体 sender）
- `getPublicKey(address receiver)` → bytes
- `getDelegate(address receiver)` → address
- `isFriend(address receiver, address addr)` → bool
- `isBlacklisted(address receiver, address addr)` → bool
- `getFriendsCount(address receiver)` → uint256
- `getFriends(address receiver, uint256 offset, uint256 limit)` → (address[] memory, bool hasMore)
- `getBlacklistCount(address receiver)` → uint256
- `getBlacklist(address receiver, uint256 offset, uint256 limit)` → (address[] memory, bool hasMore)
- `getMessage(uint256 messageId)` → Message
- `getDeliveryById(uint256 deliveryId)` → Delivery
- `getReceiverDeliveries(address receiver, uint256 round, address sender, uint256 offset, uint256 limit)` → (Delivery[] memory, bool hasMore)

### 事件（KV 风格）

- `MessageCreated(messageId, encrypted, extraFormat)`
- `DeliveryCreated(deliveryId, messageId, sender, receiver, round, blockNumber, fee)`
- `ConfigUpdated(address indexed user, key, value)` 或按配置项分别事件

---

## 7. 边界情况

- maxSupply == totalSupply → 默认 fee = 0
- sendBroadcastByMessageId：messageId 必须存在，message.encrypted 必须为 false
- 任意 receiver 为 address(0) → revert；sendToMany、sendBroadcast、sendBroadcastByMessageId 中 receivers[] 为空 → revert
- receivers[] 含重复地址：不 revert，由发送方承担。addFriends 重复 add 为 no-op，若在黑名单则先移出黑名单；addToBlacklist 若已在黑名单为 no-op，若在好友列表则先解除好友；remove 不存在的为 no-op
- publicKey：设为空 bytes 表示清除
- addFriends：若待加入地址在黑名单，则先自动移出黑名单再加入好友
- addToBlacklist：若待加入地址在好友列表，则先自动解除好友再加入黑名单
- addFriends/removeFriends/addToBlacklist/removeFromBlacklist 传入空数组为 no-op；For 变体 receiver == address(0) → revert
- getMessage(0)、getDeliveryById(0) 等无效 ID → revert（MessageNotFound 或等效）
- 构造函数 token_ == address(0) → revert

---

## 8. 依赖

- ILOVE20Token（maxSupply、totalSupply、transferFrom、transfer、burn）
- Phase（继承）

---

## 9. 补充与待确认

### 9.1 已补充

- getDelegate 已加入 View
- 实际 fee=0 时跳过转账；配置 fee=0 表示使用默认定价
- For 变体需 Unauthorized 错误
- receivers 重复：不 revert，由发送方承担
- Message/Delivery ID 从 1 起始

### 9.2 审阅发现的问题

| 问题 | 处理 |
|------|------|
| ~~getDefaultFee 除零~~ | maxSupply 不会为 0，无需处理 |
| **sendToMany 空数组** | receivers.length==0 时应 revert，与 sendBroadcast 一致 |
| **缺失错误** | `ArraysLengthMismatch`（sendToMany 各数组长度不一致）、`MessageNotFound`（sendBroadcastByMessageId 的 messageId 不存在） |
| **addFriends 重复** | 已存在的好友再次 add 应 no-op，不重复写入 friendsList |
| **removeFriends 不存在** | 移除不在列表中的地址应 no-op |
| **已补充 View** | getFee、isFriend、isBlacklisted 已加入接口 |

### 9.3 隐式约定（实现时注意）

- 发送前发送方须 `approve(chat, amount)`；fee=0 时无需 approval
- `block.number < originBlocks` 时 Phase 未启动，发送会因 `roundByBlockNumber` revert
- 外部调用顺序遵循 checks-effects-interactions，token 为标准 ERC20 无回调，重入风险低

### 9.4 自检清单（供 Review 参考）

- [ ] 费用逻辑：好友=0，配置>0 用配置，配置=0 用默认公式；1% burn / 99% receiver
- [ ] 好友与黑名单互斥：addFriends 先移出黑名单，addToBlacklist 先解除好友
- [ ] 双索引一致：receiverRoundDeliveryIds 与 receiverRoundSenderDeliveryIds 同步更新
- [ ] ID 从 1 起始；无效 ID 查询 revert
- [ ] sendToMany 五数组长度一致；空数组 revert
- [ ] 费用分配：burnAmount = fee/100，receiverAmount = fee - burnAmount，无尾数滞留
- [ ] 任意 receiver 为 address(0) 时 revert
