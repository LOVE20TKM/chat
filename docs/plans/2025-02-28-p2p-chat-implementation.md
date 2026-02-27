# LOVE20 P2P 聊天实现计划

> **For Claude:** 必须使用 superpowers:executing-plans 按任务逐步执行本计划。

**目标：** 按 `docs/plans/2025-02-28-p2p-chat-design.md` 实现 LOVE20 点对点聊天协议。

**架构：** LOVE20Chat 继承 Phase 以对齐轮次。Message（内容）与 Delivery（路由）分开存储。接收方配置：fee、publicKey、friends、blacklist。双索引：receiverRoundDeliveryIds + receiverRoundSenderDeliveryIds。

**技术栈：** Solidity 0.8.17、Foundry、OpenZeppelin (IERC20)、ILOVE20Token、IPhase。

**参考：** 设计文档 `docs/plans/2025-02-28-p2p-chat-design.md`

**测试依赖：** 需 Mock ILOVE20Token（maxSupply、totalSupply、transferFrom、transfer、burn、approve）用于测试。

---

## 任务 1：接口与常量

**涉及文件：**
- 新建：`src/interfaces/ILOVE20Chat.sol`（错误定义在 ILOVE20Chat 内，无需改 ILOVE20Token）

**步骤 1：** 创建 `ILOVE20Chat.sol`，包含：
- `struct Message { bytes body; bool encrypted; uint8 extraFormat; bytes extraData; }`
- `struct Delivery { uint256 messageId; address sender; address receiver; uint256 blockNumber; }`
- `uint256 constant MAX_MESSAGE_SIZE = 32_768;`
- `uint256 constant BURN_BPS = 100;` // 1%
- 错误：`InvalidReceiver`、`MessageTooLarge`、`InvalidPublicKey`、`SenderBlacklisted`、`InvalidMessageForRef`、`MessageNotFound`、`ArraysLengthMismatch`、`Unauthorized`（account/sender 非本人且非 delegate 时鉴权失败）
- 事件（KV 风格、一般现在时）：`MessageCreate`、`DeliveryCreate`、`FeeSet`、`PublicKeySet`、`FriendUpdate`、`BlacklistUpdate`、`DelegateSet`

**步骤 2：** 将错误定义加入接口（或单独的 ILOVE20ChatErrors）

**步骤 3：** 提交

```bash
git add src/interfaces/ILOVE20Chat.sol
git commit -m "feat(chat): add ILOVE20Chat interface and constants"
```

---

## 任务 2：LOVE20Chat 合约骨架

**涉及文件：**
- 修改：`src/LOVE20Chat.sol`
- 测试：`test/LOVE20Chat.t.sol`

**步骤 1：** 编写失败测试 `testConstructorStoresTokenAndPhase`（需先部署 Mock ILOVE20Token）

```solidity
function testConstructorStoresTokenAndPhase() public {
    LOVE20Chat c = new LOVE20Chat(address(token), 0, 30126);
    assertEq(c.LOVE20_TOKEN_ADDRESS(), address(token));
    assertEq(c.originBlocks(), 0);
    assertEq(c.phaseBlocks(), 30126);
}
```

**步骤 2：** 执行 `forge test -v` → 预期失败（无 token()，构造函数不匹配）

**步骤 3：** 实现 LOVE20Chat 继承 Phase：constructor(token_, originBlocks_, phaseBlocks_)、Phase(originBlocks_, phaseBlocks_)、存储 token、添加 LOVE20_TOKEN_ADDRESS() view

**步骤 4：** 执行 `forge test -v` → 预期通过

**步骤 5：** 提交

```bash
git add src/LOVE20Chat.sol test/LOVE20Chat.t.sol
git commit -m "feat(chat): LOVE20Chat extends Phase, constructor"
```

---

## 任务 3：接收方配置存储与 setter

**涉及文件：**
- 修改：`src/LOVE20Chat.sol`
- 测试：`test/LOVE20Chat.t.sol`

**步骤 1：** 为 setFee、setPublicKey、addFriends、removeFriends、addToBlacklist、removeFromBlacklist、setDelegate（统一 account 参数，address(0) 清除）编写失败测试

**步骤 2：** 实现存储：`mapping(address => uint256) fee`、`mapping(address => bytes) publicKey`、`mapping(address => mapping(address => bool)) friends`、`mapping(address => address[]) friendsList`（与 friends 映射同步，用于 getFriendsCount/getFriends 分页）、`mapping(address => mapping(address => bool)) blacklist`、`mapping(address => address[]) blacklistList`（用于 getBlacklistCount/getBlacklist 分页）、`mapping(address => address) delegate` — 单一代理，address(0) 表示无

**步骤 3：** 实现 setter（统一 account/receiver 参数，调用者须为 account/receiver 或其 delegate）、setDelegate 非零设置/零清除、校验（publicKey 为 0 或 65 字节）、addFriends 重复 no-op 且若在黑名单则先 removeFromBlacklist、addToBlacklist 若在好友则先 removeFriends、remove 不存在 no-op、emit 事件

**步骤 4：** 运行测试 → 通过，提交

---

## 任务 4：Message & Delivery 存储 + send (1v1)

**涉及文件：**
- 修改：`src/LOVE20Chat.sol`
- 测试：`test/LOVE20Chat.t.sol`

**步骤 1：** 编写 send() 失败测试：1v1、无费（好友）、消息已存储

**步骤 2：** 实现：nextMessageId、nextDeliveryId（从 1 起始）、messages、deliveries、receiverRoundDeliveryIds、receiverRoundSenderDeliveryIds

**步骤 3：** 实现 send()：校验（receiver≠0）、检查黑名单、费用（好友=0）、transfer+burn+receiver、创建 Message+Delivery、更新索引、emit

**步骤 4：** 运行测试 → 通过，提交

---

## 任务 5：费用逻辑（默认公式、1% burn、99% 归接收方）

**涉及文件：**
- 修改：`src/LOVE20Chat.sol`
- 测试：`test/LOVE20Chat.t.sol`

**步骤 1：** 编写测试：非好友发送、费用来自配置；配置 fee=0 时使用默认定价公式；实际 fee=0（好友或 defaultFormula 为 0）时跳过转账；1% burn、99% 给接收方；fee 非 100 倍数时无尾数滞留（receiver 得 fee - fee/100）

**步骤 2：** 实现 _computeFee()，费用分配 burnAmount=fee/100、receiverAmount=fee-burnAmount，处理 transferFrom、burn、transfer

**步骤 3：** 运行测试 → 通过，提交

---

## 任务 6：sendToMany、sendBroadcast

**涉及文件：**
- 修改：`src/LOVE20Chat.sol`
- 测试：`test/LOVE20Chat.t.sol`

**步骤 1：** 为 sendToMany（不同 body，encrypted/extraFormat/extraData 为数组，空数组 revert，长度不一致 revert）和 sendBroadcast（同一 body、N 个接收方）编写测试

**步骤 2：** 实现上述方法（sendToMany/sendBroadcast/sendBroadcastByMessageId 中任一 receiver==0 则 revert）

**步骤 3：** 运行测试 → 通过，提交

---

## 任务 7：sendBroadcastByMessageId

**涉及文件：**
- 修改：`src/LOVE20Chat.sol`
- 测试：`test/LOVE20Chat.t.sol`

**步骤 1：** 编写测试：sendBroadcastByMessageId(receivers[], messageId) 复用 messageId，不新增内容，仅新增 delivery；encrypted 时 revert

**步骤 2：** 实现 sendBroadcastByMessageId

**步骤 3：** 运行测试 → 通过，提交

---

## 任务 8：View 函数（getMessage、getDeliveryById、getReceiverDeliveries）

**涉及文件：**
- 修改：`src/LOVE20Chat.sol`
- 测试：`test/LOVE20Chat.t.sol`

**步骤 1：** 为 getDefaultFee、getFee、getPublicKey、getDelegate、isFriend、isBlacklisted、getFriendsCount/getFriends（分页）、getBlacklistCount/getBlacklist（分页）、getMessage、getDeliveryById、getReceiverDeliveries、getReceiverDeliveriesBySender（分页）编写测试

**步骤 2：** 实现所有 view 函数

**步骤 3：** 运行测试 → 通过，提交

---

## 任务 9：边界与集成测试

**涉及文件：**
- 修改：`test/LOVE20Chat.t.sol`

**步骤 1：** 增加测试：构造函数 token==0 revert、account/receiver 为 address(0) revert、send/sendToMany/sendBroadcast/sendBroadcastByMessageId 中 receiver==0 revert、黑名单 revert、body+extraData > 32KB revert、publicKey 长度校验、maxSupply==totalSupply 时 fee=0、fee=0 跳过转账、费用尾数归接收方、account/sender 非本人且非 delegate 时 Unauthorized、receivers 重复不 revert、addFriends 若在黑名单则先移出、addToBlacklist 若在好友则先解除、空数组 no-op、getMessage(0)/getDeliveryById(0) revert

**步骤 2：** 运行完整测试套件 → 通过，提交

---

## 执行方式

**计划已保存至 `docs/plans/2025-02-28-p2p-chat-implementation.md`。**

两种执行方式：

1. **本会话（子代理驱动）** — 为每个任务派发子代理，任务间做代码审查，快速迭代
2. **独立会话（并行）** — 新建会话并使用 executing-plans，按计划分批执行

**选哪种？**
