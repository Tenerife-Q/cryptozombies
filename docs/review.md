# Solidity 复习手册（CryptoZombies · Hardhat 3）

> 适用对象：本仓库中 CryptoZombies 前 5 课的合约与测试。
> 技术栈：Hardhat **3.22.0**、Solidity **0.8.34**、Node 22、**TypeScript + Mocha + ethers**（ESM）。
> 现有测试：5 个测试文件、23 个用例。

这份手册不是 [lesson1.md](lesson1.md) ~ [lesson5.md](lesson5.md) 的复述，而是一份**检索 + 自测**用的复习稿。建议用法：

1. 先看“仓库地图”，知道每个知识点在哪个文件里。
2. 读“语法速查”时同时打开对应合约，别只看不敲。
3. 先遮住答案做“自测题”，答不上来的再回代码里找。
4. 最后做“动手练习”：改合约、补测试，确认自己真的能迁移知识。

常用命令：

```bash
npx hardhat test mocha                       # 只跑 TypeScript/Mocha 测试
npx hardhat test mocha --grep ZombieAttack   # 按名称过滤
npx hardhat build && npx tsc --noEmit        # 改了合约后：先编译，再做类型检查
```

> 两个与复习无关但容易踩的仓库现状：
> - `package.json` 中的 `npm test` 还是 Hardhat 模板占位（会直接报 “no test specified”），跑测试请用 `npx hardhat test mocha`。
> - `ignition/modules/Counter.ts` 引用的 `Counter` 合约已经不在仓库里；这是模板残留，不影响本手册的内容。

---

## 0. 仓库地图

| 课程 | 合约（按继承顺序） | 这一课新增的语法 / 机制 | 对应测试 |
| --- | --- | --- | --- |
| Lesson 1 | [ZombieFactory.sol](../contracts/ZombieFactory.sol) | 状态变量、`constant`、`struct`、动态数组、`mapping`、`event`、`require`、`keccak256`、可见性、`memory`、`view`、`msg.sender` | [ZombieFactory.ts](../test/ZombieFactory.ts) |
| Lesson 2 | [ZombieFeeding.sol](../contracts/ZombieFeeding.sol) | `import`、`interface`、`address` 转接口、继承、跨合约调用、多返回值解构、`Zombie storage`、字符串哈希比较 | [ZombieFeeding.ts](../test/ZombieFeeding.ts) |
| Lesson 3 | [ZombieHelper.sol](../contracts/ZombieHelper.sol) | 带参数 `modifier`、`_;`、`calldata`、`new uint256[](...)`、`for` 循环、`external view` | [ZombieHelper.ts](../test/ZombieHelper.ts) |
| Lesson 4 | [ZombieAttack.sol](../contracts/ZombieAttack.sol) | 链上伪随机数、`randNonce` 状态变量、`storage` 引用、`internal` / `external`、边界条件 | [ZombieAttack.ts](../test/ZombieAttack.ts) |
| Lesson 5 | [ZombieOwnership.sol](../contracts/ZombieOwnership.sol) | 接口实现、`override`、`Transfer` / `Approval` 事件、`approve`、`transferFrom`、`delete`、内部转账函数、ERC721 | [ZombieOwnership.ts](../test/ZombieOwnership.ts) |
| 测试辅助 | [MockKitty.sol](../contracts/MockKitty.sol) | 外部合约替身（mock）、`pure` 函数读取 `constant` | 被 Feeding / Attack 测试使用 |

整体继承链：

```text
ZombieFactory
   └─ ZombieFeeding
        └─ ZombieHelper
             └─ ZombieAttack
                  └─ ZombieOwnership (同时实现 IERC721)
```

**重要：部署 `ZombieOwnership` 时，部署的是“一个”合约。** 父合约的代码和状态会被编译进同一个合约里；不是先部署 Factory 再部署 Feeding，也不是工厂模式。测试里直接

```ts
await ethers.deployContract("ZombieOwnership")
```

就包含了前面所有课程的功能。

---

## 1. 最小术语表

| 术语 | 在本项目中的含义 |
| --- | --- |
| EVM | 以太坊虚拟机，执行 Solidity 编译后字节码的运行时。 |
| 账户 | 由 20 字节地址标识。既有外部账户（EOA，钱包），也有合约账户。合约本身也有地址。 |
| 交易 | 由外部账户签名并发送的写操作；矿工/验证者打包进区块。`view` 函数的普通 RPC 查询通常调用 `eth_call`，不是交易。 |
| Gas | 执行和存储计算资源的计量单位。写 storage 很贵；回滚（revert）也消耗已经执行部分的 gas。 |
| 状态（state） | 合约的持久化数据，即状态变量。读取来自 storage，写入会改变链上状态。 |
| storage slot | storage 按 32 字节一个槽位组织；第一个占用 storage 的状态变量通常在 slot 0，依声明顺序和打包规则排列。 |
| ABI | 函数选择器、参数与返回值的编码约定。`interface` 是 ABI 在 Solidity 中的表达方式。 |
| revert | 回滚当前这笔交易/调用所产生的一切状态变化，返回失败。 |
| EOA | 外部拥有账户，由私钥控制。`msg.sender` 可以是 EOA，也可以是合约。 |

> 一句话：**`msg.sender` 是“直接发起当前调用”的地址；立即外层的调用者是谁，它就是谁。**

---

## 2. 语法速查

### 2.1 合约骨架、编译与继承

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./ZombieFactory.sol";

interface KittyInterface {
    function getKitty(uint256 _id) external view returns (/* ... */);
}

contract ZombieFeeding is ZombieFactory {
    // ...
}
```

- `// SPDX-License-Identifier: MIT`：许可证标识，现代 Solidity 编译器会提示必须写。
- `pragma solidity ^0.8.20`：要求编译器版本 `>=0.8.20 <0.9.0`；本仓库在 [hardhat.config.ts](../hardhat.config.ts) 中实际选的是 0.8.34。
- `import`：把另一个源文件里的定义带入当前文件。
- `contract`：合约，拥有代码和持久化状态，部署后是一个合约账户。
- `interface`：只有函数签名和事件声明，没有实现；用来约束外部合约的 ABI。这里 [KittyInterface](../contracts/ZombieFeeding.sol#L9-L23) 和 [IERC721](../contracts/ZombieOwnership.sol#L8-L16) 都是接口。
- `contract X is Y`：继承。`X` 自动拥有 `Y` 的 `public` / `internal` 状态变量和函数，以及 `external` 函数（外部可调用）；`private` 成员不可访问。
- `import` 和 `is` 是两件事：`import` 让父合约名字在当前文件可见，`is` 才真正继承它的状态和函数。

**需要分清的两点：**

1. **继承是“合并”而不是“调用另一个合约”。** `msg.sender` 不会因为继承了 `ZombieFactory` 就改变。
2. **部署子合约不需要先部署父合约。** 父合约的代码被编译进子合约；父合约的状态变量占据子合约存储布局的前面部分。

### 2.2 类型、常量与默认值

本仓库出现的值类型：

| 类型 | 例子 | 说明 |
| --- | --- | --- |
| `uint256` | `dna`、`zombieId` | 256 位无符号整数；EVM 的标准字长。 |
| `uint32` | `level`、`readytime` | 更小的无符号整数，用来和同结构体中的其他字段打包。 |
| `uint16` | `winCount`、`lossCount` | 同上。 |
| `bool` | `getKitty` 的返回值 | 布尔值。 |
| `address` | `msg.sender`、`zombieToOwner` 的值 | 20 字节账户地址。 |

引用类型：

| 类型 | 例子 | 说明 |
| --- | --- | --- |
| `string` | `name`、`_species` | 动态长度字符串。 |
| `struct` | `Zombie` | 多个字段的组合。 |
| 动态数组 | `Zombie[] zombies` | 通过 `push` 扩容（storage 中）。 |
| `mapping` | `mapping(uint256 => address)` | 键值映射，不能遍历。 |

要点：

- 未赋值的变量有默认值：整数为 0，`bool` 为 `false`，`address` 为 `address(0)`，字符串为空。
- Solidity 0.8 的算术默认**带溢出/下溢检查**；例如 `uint256` 减到负数会 revert。
- 常量：

  ```solidity
  uint256 public constant dnaDigits = 16;
  uint256 public constant dnaModulus = 10 ** dnaDigits;
  uint32 public constant cooldownTime = 1 days;
  ```

  `constant` 的值在编译期确定，不占用 storage 槽位。`public constant` 也会生成一个读取函数；测试里就是 `zombieFactory.dnaDigits()`。
- 类型转换要显式写：

  ```solidity
  uint32(block.timestamp + cooldownTime)       // 压缩成 uint32
  uint256(keccak256(abi.encodePacked(_str)))  // bytes32 -> uint256
  KittyInterface(_address)                    // address -> 合约/接口类型
  ```

  转换 `address` 为接口类型只是把它当成某个 ABI 的调用目标，**不会校验地址上真的有这条函数**。
- 单位字面量：`1 days` 就是 86400 秒；常用还有 `seconds`、`minutes`、`hours`、`weeks`。
- `address(0)` 表示零地址；`delete x` 把 `x` 重置为该类型的零值。
- `string` 不能用 `==` 比较；比较两个字符串通常比较它们的哈希（见 2.8）。

### 2.3 struct、数组、mapping

```solidity
struct Zombie {
    string name;
    uint256 dna;
    uint32 level;
    uint32 readytime;
    uint16 winCount;
    uint16 lossCount;
}

Zombie[] public zombies;
mapping(uint256 => address) public zombieToOwner;
mapping(address => uint256) public ownerZombieCount;
```

- 如果要在函数内更新结构体字段，真正需要写的是类似：

  ```solidity
  Zombie storage myZombie = zombies[_zombieId];
  myZombie.level++;
  ```

  其中 `storage` 是**引用**；如果写成 `Zombie memory myZombie = ...`，改动的是临时副本，函数结束就丢了。

- 创建结构体的位置参数顺序就是字段声明顺序：

  ```solidity
  zombies.push(Zombie(_name, _dna, 1, uint32(block.timestamp + cooldownTime), 0, 0));
  ```

  `.push()` 没有返回新下标；因此代码用 `zombies.length - 1` 作为新 ID。

- `.push()` / `.pop()` 属于 **storage 动态数组**。在 `memory` 中创建的数组长度固定，没有 `.push()`：

  ```solidity
  uint256[] memory result = new uint256[](n);
  result[0] = 10;
  ```

- `mapping` 没有 `.length`，也不能遍历；`delete mapping[key]` 只清除指定键，不能 `delete` 整个 mapping。未写入的键读取时返回零值。
- 状态变量一旦是 `public`，编译器会自动生成 getter：
  - `uint256 public x` → `x()`
  - `mapping(K => V) public m` → `m(key)`
  - 数组 `T[] public arr` → `arr(index)`；如果元素是 struct，返回其各字段组成的元组。

  所以测试里用 `zombies(0)` 读第 0 只僵尸，用 `zombieToOwner(0)` 读主人。**从合约外部不能写 `zombies[0]`，那是合约内部访问 storage 的语法。**

### 2.4 函数：可见性、可变性、返回值

```solidity
function attack(uint256 _zombieId, uint256 _targetId)
    external
    onlyOwnerOf(_zombieId)
{ /* ... */ }
```

函数的可见性：

| 可见性 | 外部调用 | 本合约内部调用 | 子合约内部调用 | 备注 |
| --- | --- | --- | --- | --- |
| `external` | 可以 | 不能直接调用 | 不能直接调用 | 只有外部调用才能进入；内部调用要写 `this.f()` |
| `public` | 可以 | 可以 | 可以 | 最通用 |
| `internal` | 不能 | 可以 | 可以 | 继承体系内部复用 |
| `private` | 不能 | 可以 | 不能 | 只属于当前合约 |

补充：

- 普通函数必须显式写可见性（构造函数除外）；状态变量默认是 `internal`（可以显式写 `public` / `private`）。
- 下划线前缀（`_createZombie`、`_zombieId`）是社区命名习惯，不是语法规则。
- `this.f()` 是一次**外部调用**：`msg.sender` 会变成当前合约自己的地址。这也是为什么仓库里的 [feedAndMultiply](../contracts/ZombieFeeding.sol#L36-L71) 必须是 `public`：`feedOnKitty` 和 `attack` 要在内部直接调用它，内部调用会保留原来的 `msg.sender`。
- 在 `external` 函数中只读的引用类型参数，常用 `calldata`；需要内部调用的 `public` 函数参数则用 `memory`。

函数的可变性：

```solidity
function _generateRandomDna(string memory _str) private view returns (uint256) {
    uint256 rand = uint256(keccak256(abi.encodePacked(_str)));
    return rand % dnaModulus;
}
```

- `view`：读状态但不修改状态；外部通过 `eth_call` 调用时通常不需要用户发交易、不支付 gas。
- `pure`：不读状态也不修改状态。**常量不算运行时状态读取**，所以 `MockKitty.getKitty` 可以声明为 `pure` 并返回 `constant genes`。
- `view` 的约束比 `pure` 松。通常只读常量的函数可以写 `pure`；仓库中 `_generateRandomDna` 只读取常量 `dnaModulus`，写 `view` 是合法的（写 `pure` 也编译得过）。
- **`view` 不等于执行免费**：如果它被另一个写状态的函数在交易内部调用，循环、存储读取仍然消耗该交易的 gas；只有从链外通过 RPC 做只读调用时，用户通常不发交易。

返回值与元组解构：

```solidity
function getKitty(uint256 _id) external view returns (/* 10 个值 */);

(,,,,,,,,,kittyDna) = kittyContract.getKitty(_kittyId);
```

- `returns (...)` 可以返回多个值。
- `(,,,,,,,,,kittyDna)` 表示忽略前 9 个返回值，只取第 10 个 `genes`。
- 函数也可以返回引用类型，但必须写清楚数据位置，例如 `returns (uint256[] memory)`。

### 2.5 数据位置：storage / memory / calldata

| 位置 | 生命周期 | 能否修改 | 典型用途 |
| --- | --- | --- | --- |
| `storage` | 持久化在链上，交易后仍存在 | 可以；修改会写 storage | 引用状态变量或状态数组中的元素 |
| `memory` | 当前函数/调用期间存在 | 可以；不会自动写回 storage | 临时计算、复制后修改、组装返回值 |
| `calldata` | 外部调用携带的只读输入 | 不可以 | `external` 函数中只读的引用类型参数 |

三个对应本仓库的例子：

```solidity
// 1) storage 引用：直接指向链上那只僵尸
Zombie storage myZombie = zombies[_zombieId];

// 2) memory 副本：复制一份，改它不会改链上
Zombie memory copy = zombies[_zombieId];

// 3) calldata：外部传来的名字，只读、不复制
function changeName(uint256 _zombieId, string calldata _newName) external { ... }
```

关键区别：

- `storage` 是指针，不是拷贝。读取 `myZombie.dna` 依然会发生 storage 读取成本。
- `memory` 是副本。`copy.level++` 只改内存；函数结束后副本销毁。
- `calldata` 是只读输入。`zombies[_zombieId].name = _newName;` 是把 calldata 的内容复制进 storage，**不是**在修改 `_newName` 本身。
- 函数参数和局部引用类型变量需要显式声明数据位置；本仓库都显式写了。

### 2.6 modifier、require 与回滚

```solidity
modifier aboveLevel(uint256 _level, uint256 _zombieId) {
    require(zombies[_zombieId].level >= _level, "ZombieHelper: Zombie level is too low");
    _;   // 在这里插入被修饰函数的函数体
}

function changeName(uint256 _zombieId, string calldata _newName)
    external
    aboveLevel(2, _zombieId)
{
    require(zombieToOwner[_zombieId] == msg.sender, "ZombieHelper: Only owner can change name");
    zombies[_zombieId].name = _newName;
}
```

- modifier 像“函数的前置/后置拦截器”；`_;` 是**函数体的插入点**，不是占位符注释。
- 修饰符代码在函数体之前执行。因此 `changeName` 在“等级 1 且调用者不是主人”时，会先报 `Zombie level is too low`，不会走到函数体里的 `Only owner` 检查。
- 多个 modifier 按从左到右的顺序包裹函数体（外层先执行）。
- `require(condition, "message")`：条件不成立时 revert 整笔交易，并带上错误信息。Solidity 0.8 默认会恢复本次调用中的所有状态修改；但已经消耗的 gas 不会退回。
- 常用模式：

  ```solidity
  require(msg.sender == zombieToOwner[_zombieId], "Not owner");
  ```

  但同样的检查反复出现时，抽成 modifier 更利于审计，例如 [onlyOwnerOf](../contracts/ZombieAttack.sol#L18-L21)。

### 2.7 事件（event）

```solidity
event NewZombie(uint256 indexed zombieId, string name, uint256 dna);
event Transfer(address indexed _from, address indexed _to, uint256 indexed _tokenId);
event Approval(address indexed _owner, address indexed _approved, uint256 indexed _tokenId);

emit NewZombie(id, _name, _dna);
```

- 事件用于把日志写到交易收据，供前端、索引器、测试读取；**合约代码本身不能读取事件**。
- `indexed` 参数最多 3 个（非匿名事件）。事件签名本身占一个 topic，indexed 参数进入其他 topic；链下可按它们过滤。
- 测试里用 Chai matcher 验证：

  ```ts
  await expect(tx).to.emit(zombieFactory, "NewZombie").withArgs(0, name, dna);
  ```

- 事件不是“函数调用”；`emit` 不会执行任何函数。

### 2.8 全局变量与哈希

本仓库用到的全局对象：

- `msg.sender`：当前调用的直接发起者。Alice 直接调用时是 Alice；合约 A 调用合约 B 时，在 B 里是 A 的地址。
- `block.timestamp`：当前区块声明的时间戳（Unix 秒）。由出块者填写，受共识规则约束，但**不是密码学安全随机源**。
- `block.number`、`msg.value`、`address(this)` 等在本仓库没有使用（`payable` / `msg.value` 也未涉及）。

哈希：

```solidity
uint256 rand = uint256(keccak256(abi.encodePacked(_str)));
if (keccak256(abi.encodePacked(_species)) == keccak256(abi.encodePacked("kitty"))) { ... }
```

- `keccak256(bytes)` 返回 `bytes32`，强转成 `uint256` 后才能做取模。
- `abi.encodePacked` 把参数紧密拼接成字节。用单个字符串做哈希比较是安全的常见写法；但多个动态类型参数使用 packed 编码时可能产生拼接歧义，因此一般优先 `abi.encode`（本仓库的这段教学代码没有涉及该攻击面）。
- `keccak256` 是以太坊使用的 Keccak-256，不是 NIST 的 SHA3-256；两者填充规则不同。
- 字符串不能 `==`，所以比较内容要用哈希；哈希相等即认为内容相同（依赖碰撞抗性）。

### 2.9 测试与 Hardhat 3（够用版）

```ts
import { expect } from "chai";
import { network } from "hardhat";
import type { ZombieAttack } from "../types/ethers-contracts/ZombieAttack.js";

const { ethers, networkHelpers } = await network.create();

describe("ZombieAttack", function () {
  it("...", async function () {
    const [alice, bob] = await ethers.getSigners();
    const c = await ethers.deployContract("ZombieAttack");
    await expect(c.connect(bob).attack(0, 1)).to.be.revertedWith("...");
  });
});
```

- Hardhat 3 只用 ESM，所以测试里可以顶层 `await`。
- `network.create()` 创建一个隔离的测试网络连接；ethers 工具箱把 `ethers`、`networkHelpers` 挂在上面。
- `ethers.getSigners()` 返回测试账户；`deployContract` 默认用第一个 signer 部署。
- 生成的类型在 `types/ethers-contracts/`，由编译产物生成；所以改了合约之后先 `npx hardhat build`，再 `npx tsc --noEmit`。
- Chai 断言：
  - `.to.emit(contract, "Transfer").withArgs(...)`
  - `.to.be.revertedWith("错误字符串")`
- `networkHelpers` 是测试专用能力：
  - `time.latest()`、`time.setNextBlockTimestamp(ts)`。
  - `setStorageAt(address, slot, value)` 直接改测试节点的 storage，绕过 Solidity 逻辑。**生产合约不允许这样做；测试里用它只是为了缩短场景。**
- `beforeEach` 每次部署新合约，避免测试间共享状态。所有测试都部署完整子合约（如 `ZombieAttack`、`ZombieOwnership`），验证继承链是真实生效的。

### 2.10 本仓库没用到、但读其他合约很快会遇到的语法

| 语法 | 一句话说明 |
| --- | --- |
| `constructor() { ... }` | 部署时执行一次，用来初始化状态；不能有返回值。状态变量声明处的初始值也在部署时执行。 |
| `immutable` | 部署后不可改，但可以在构造函数里赋值；和 `constant` 不同，它的值可以依赖构造参数。 |
| `payable` / `msg.value` | 函数只有标了 `payable` 才能接收 ETH；`msg.value` 是随调用附带的 wei 数。本游戏没有涉及支付。 |
| `address payable` | 既能当地址又能接收 ETH 的类型；普通 `address` 不能直接 `transfer` / `send`。 |
| `abstract contract` | 含有未实现函数的抽象合约，不能直接部署，只能被继承。 |
| 自定义错误 | `error NotOwner(); revert NotOwner();`，比长字符串 `require` 更省字节码/gas，现代合约常用。 |
| `enum` / `library` | 枚举（有限取值）和库（可复用的内部/外部函数）；本仓库未涉及。 |

---

## 3. 执行模型：完整走一遍 `attack(0, 1)`

这是把“语法”串成“运行时”的最好例子。假设 Alice 拥有 0 号僵尸，Bob 拥有 1 号僵尸，Alice 调用 `attack(0, 1)`。

1. **交易进入函数**：`msg.sender = Alice`，`block.timestamp = T`。
2. **`onlyOwnerOf(0)` 执行**：`require(Alice == zombieToOwner[0])`；不通过就 revert。
3. **取得 storage 引用**：

   ```solidity
   Zombie storage myZombie = zombies[0];
   Zombie storage enemyZombie = zombies[1];
   ```

   这里没有复制结构体；后续 `myZombie.level++` 直接写链上。
4. **生成伪随机数**：`randMod(100)`：
   - `randNonce` 从 0 变成 1；
   - `keccak256(abi.encodePacked(block.timestamp, msg.sender, 1))` 转成 `uint256`；
   - `% 100` 得到 0–99。
5. **判胜负**：当前代码 `rand <= 70` 在赢的分支。
6. **赢的分支**：
   - `myZombie.winCount++`、`myZombie.level++`、`enemyZombie.lossCount++`；
   - 调用继承来的 `feedAndMultiply(0, enemyZombie.dna, "zombie")`。这是**内部调用**，所以 `msg.sender` 仍然是 Alice；
   - `feedAndMultiply` 再次检查 `zombieToOwner[0] == msg.sender`；
   - 新 DNA = `(0 号 DNA + 1 号 DNA) / 2`（`"zombie"` 不触发猫咪基因）；
   - `_createZombie("NoName", newDna)`：`zombies.push`、`zombieToOwner[newId] = Alice`、`ownerZombieCount[Alice]++`、`emit NewZombie(...)`。**子代归 Alice，不归僵尸。**
7. **输的分支**：只更新 `myZombie.lossCount` 和 `enemyZombie.winCount`，不生成子代。
8. **原子性**：上述任何一步 revert，整笔交易的状态修改全部回滚；但已消耗的 gas 不退。
9. **可预测性**：交易发起者可以预先计算各种时间戳下的结果；测试里的 `findAttackTimestamp` 就是这么做的。

从 ERC721 视角看，第 6 步的 `_createZombie` 其实是在“铸造”一个新 NFT；`zombieToOwner` 就是 NFT 的所有权账本，`zombieApprovals` 是单 token 授权账本。

---

## 4. 安全与标准检查表

### 4.1 访问控制

- [x] `attack` 有 `onlyOwnerOf(_zombieId)`。
- [x] `changeName` / `changeDna` 既有等级 modifier，也有主人 `require`。
- [x] 在本实现中 `approve` 只能由 owner 调用。
- [x] `transferFrom` 检查调用者是否为 owner 或已授权者。
- [ ] **`setKittyContractAddress` 没有权限控制**（[ZombieFeeding.sol:31](../contracts/ZombieFeeding.sol#L31)）。任何人都可以把外部 Kitty 合约地址替换成自己的恶意合约；其 `getKitty` 可以返回任意基因或直接 revert。真实项目应加 `onlyOwner`。
- [ ] **`feedAndMultiply` 是 `public` 且接受任意 `_targetDna`**（[ZombieFeeding.sol:36](../contracts/ZombieFeeding.sol#L36)）。只要是自己拥有的僵尸，就可以绕过 `feedOnKitty` 直接指定目标 DNA 生成后代；获取特定 DNA 僵尸不再依赖 Kitty 或等 `changeDna` 的等级 20 门槛。它不修改既有僵尸的 DNA，也不偷资产，但属于设计层面的信任/游戏规则问题；如果设计意图是只允许特定来源，应改成 `internal` 或增加来源校验。
- [ ] **`readytime` / `cooldownTime` 只被写入，从未被检查**（[ZombieFactory.sol:48](../contracts/ZombieFactory.sol#L48)）。字段存在不等于限制存在；没有 `require(block.timestamp >= readytime)` 就可以无限连续繁殖/攻击。
- [ ] `attack` 没有校验目标是否存在、是否是自己（[ZombieAttack.sol:43–44](../contracts/ZombieAttack.sol#L43-L44)）。至少业务上应检查 `zombieToOwner[_targetId] != address(0)` 与 `_targetId != _zombieId`。

> **`private` 不是保密机制。** 私有状态变量仍然位于公开可读的 storage 槽位里；只是 Solidity 层面禁止其他合约直接按名字访问。测试里的 `setStorageAt` 也正说明链上数据可被节点/工具按槽位读写。

### 4.2 随机数

- [ ] 当前随机源是 `block.timestamp`、`msg.sender`、`randNonce` 的哈希（[ZombieAttack.sol:29–33](../contracts/ZombieAttack.sol#L29-L33)）。时间戳不是安全随机数；攻击者可以模拟结果，出块者也可以在允许范围内影响时间戳。
- [ ] `randNonce` 是**全局**计数器，不是每个玩家一个；加入它是为了减少相同输入重复，不是为了密码学随机。
- [ ] 测试里的 [findAttackTimestamp](../test/ZombieAttack.ts#L36-L58) 搜索一个能赢/能输的时间戳，再用 `setNextBlockTimestamp` 让下一块使用它——这直观展示了可预测性。
- 生产场景：高价值随机性应使用 Chainlink VRF、commit-reveal 等方案；不要用区块变量直接做安全随机数。

### 4.3 ERC721 与标准符合性

当前 [ZombieOwnership.sol](../contracts/ZombieOwnership.sol) 实现的是**教学用核心子集**：

- 已实现：`balanceOf`、`ownerOf`、`approve`、`transferFrom`、`Transfer`、`Approval`。
- 未实现/缺失：`safeTransferFrom`、`setApprovalForAll`、`getApproved`、`supportsInterface`（ERC165）、元数据 `name` / `symbol` / `tokenURI` 等常见扩展。
- [ownerOf](../contracts/ZombieOwnership.sol#L33-L36) 对不存在的 token 返回 `address(0)`，而不是 revert；标准要求不存在时 revert。`balanceOf(address(0))` 也没有 revert。
- `transferFrom` 的三道检查（[ZombieOwnership.sol:75–83](../contracts/ZombieOwnership.sol#L75-L83)）：
  1. `_from` 必须是当前 owner；
  2. `_to` 不能是零地址；
  3. `msg.sender` 必须是 owner 或该 token 的当前被授权者。
- `_transfer` 在所有权变更时 `delete zombieApprovals[_tokenId]`（[ZombieOwnership.sol:49](../contracts/ZombieOwnership.sol#L49)）：防止旧主人留下的授权在新主人接手后仍可转走资产。
- 授权不是转账：`approve` 只改 `zombieApprovals` 并发出 `Approval`；真正的余额/所有权变化发生在 `transferFrom`。

### 4.4 其他注意事项

- Solidity 0.8 的算术检查能阻止下溢/上溢，但**业务边界**仍要自己检查（例如本仓库的 71% 胜率）。
- 外部调用 `kittyContract.getKitty` 是 `view` 调用；返回数据来自外部合约，不能假定一定合理。恶意合约可能 revert 或返回任意 `genes`。
- 合约没有“暂停/升级/管理员提取”等能力；对于游戏教学合约足够，真实资产合约需要额外设计。
- 测试通过不代表安全审计通过；测试能证明行为，不证明“没有未考虑的攻击面”。

---

## 5. 考前速记：容易混淆的点

1. **`view` 不是“免费执行”**，只保证不改状态；外部 `eth_call` 通常不发交易，内部调用仍计 gas。
2. **`pure` 可以读取 `constant`**；`constant` 是编译期常量，不是运行时状态读取。
3. **`storage` 是引用，`memory` 是副本，`calldata` 是只读输入。**
4. **内部调用保留 `msg.sender`；`this.f()` 是外部调用，`msg.sender` 变成合约自身地址。**
5. 普通函数要写可见性（构造函数除外）；引用类型的局部变量/参数要写数据位置。
6. 字符串不能用 `==`；比较哈希。`keccak256` 不是加密。
7. `memory` 动态数组必须用 `new T[](len)` 一次定长，没有 `.push()`；`storage` 动态数组才有 `push/pop`。
8. `public` 状态变量会生成 getter；外部访问用 `zombies(0)` 这种函数形式，不是 `zombies[0]`。
9. `mapping` 不能遍历、没有 `.length`；对 mapping 使用 `delete` 只会清掉某个键。
10. 事件最多 3 个 `indexed` 参数；合约不能读取事件。
11. `require` 失败会回滚当前调用的状态，但 gas 不退。
12. `private` 不保密；storage 可被工具按槽位读取。
13. `block.timestamp` 可被出块者有限影响，不能作为安全随机数。
14. ERC721 的 `ownerOf` 对不存在 token 应 revert；本仓库的教学实现没有做到。
15. 当前 `rand <= 70` 的概率是 71/100，不是 70%。

---

## 6. 自测题（先做，再对答案）

### Lesson 1：ZombieFactory

**Q1.** `_createZombie` 为什么写成 `internal`？分别说明如果改成 `private` 和 `public` 会有什么问题。

**Q2.** `_generateRandomDna` 声明为 `view`。它没有修改状态，那它能改成 `pure` 吗？为什么？

**Q3.** 在 TypeScript 测试里怎么读取 `zombies[0]`？`zombies` 是 `public` 时 Solidity 自动生成了什么？为什么测试里写 `zombies(0)` 而不是 `zombies[0]`？

**Q4.** `createRandomZombie` 里 `require(ownerZombieCount[msg.sender] == 0, ...)`。Alice 第二次调用时，第一只僵尸会消失吗？第二次交易消耗 gas 吗？整笔交易回滚具体回滚什么？

### Lesson 2：ZombieFeeding

**Q5.** 为什么要定义 `KittyInterface`，而不是 import 完整的加密猫合约？`KittyInterface(_address)` 做了什么？如果该地址上没有匹配函数，会发生什么？

**Q6.** `feedAndMultiply` 中的 `Zombie storage myZombie` 作用是什么？如果改成 `Zombie memory myZombie`，这个函数的结果会变吗？为什么？

**Q7.** 为什么判断 `_species` 是否为 `"kitty"` 不能写 `_species == "kitty"`？仓库里怎么写的？

**Q8.** `getKitty` 返回 10 个值，`(,,,,,,,,,kittyDna)` 是什么语法？`feedOnKitty` 自己没有写 `require(zombieToOwner[...] == msg.sender)`，为什么不会漏掉权限检查？此时 `msg.sender` 是谁？

**Q9.** 只从权限和信任模型看，`setKittyContractAddress` 和 `feedAndMultiply` 各有什么值得警惕的地方？另外，`readytime` 这个字段有被用来限制冷却吗？

### Lesson 3：ZombieHelper

**Q10.** 执行 `changeName(0, "New")` 时，函数上挂了 `aboveLevel(2, _zombieId)`。modifier 在什么时候执行？`_;` 是什么？假设 0 号僵尸等级是 1，调用者也不是主人，会看到哪条错误信息？如果等级够但调用者不是主人呢？

**Q11.** `changeName` 为什么用 `string calldata _newName`？它和 `string memory` 有什么区别？`zombies[_zombieId].name = _newName;` 是在修改 `_newName` 本身吗？

**Q12.** `getZombiesByOwner` 选择在 `view` 里遍历并在 `memory` 中组装结果，而不是维护 `mapping(address => uint256[])`。这样做的好处和代价是什么？为什么 `new uint256[](n)` 要先给长度？之后为什么不能 `result.push(...)`？

**Q13.** `getZombiesByOwner` 是 `view`，是不是永远不花 gas？如果它在另一个写状态的函数内部被调用呢？

### Lesson 4：ZombieAttack

**Q14.** `randMod(100)` 返回 0–99，判断条件是 `rand <= attackVictoryProbability`，常量等于 70。实际胜率是多少？怎么改成恰好 70%？测试里哪些判断也必须跟着改？

**Q15.** `randNonce` 是 `private`，外部真的读不到吗？`randMod` 是 `internal`，如果改成 `external` 会多出什么风险？把 `randNonce` 改成 `public` 呢？

**Q16.** `attack` 里为什么两个 `Zombie` 变量都必须是 `storage`？如果误写成 `memory`，胜负计数、等级和子代分别会怎样？

**Q17.** 为什么 `feedAndMultiply` 必须是 `public`，不能是 `external`？如果 `attack` 里改成 `this.feedAndMultiply(...)` 会怎样？

**Q18.** `attack` 胜利后调用 `feedAndMultiply` 生成子代。子代归谁？整个调用链中 `msg.sender` 有没有变成合约地址？为什么？

### Lesson 5：ZombieOwnership

**Q19.** ERC721 核心接口的 `balanceOf`、`ownerOf`、`approve`、`transferFrom` 分别回答什么问题？为什么不能只把 `ownerZombieCount` 和 `zombieToOwner` 两个 mapping 暴露出去，而要包成这些函数？

**Q20.** `override` 在这里起什么作用？如果 `ownerOf` 拼成 `ownerof` 会怎样？

**Q21.** `approve(bob, 0)` 和 `transferFrom(alice, bob, 0)` 分别改变哪些状态？`approve` 需要满足什么条件？

**Q22.** 为什么 `_transfer` 里要 `delete zombieApprovals[_tokenId]`？如果不删，Bob 如何在 Alice 把僵尸转给 Charlie 后把僵尸转走？`_transfer` 为什么是 `internal`？

**Q23.** 这个 ERC721 实现相对标准还缺什么？`ownerOf` 对不存在的 token 返回 `address(0)` 有什么问题？`balanceOf(address(0))` 呢？

### 测试与 Hardhat

**Q24.** `const { ethers, networkHelpers } = await network.create();` 做了什么？为什么每个 `beforeEach` 都要重新部署？为什么可以写 `(await ethers.deployContract("ZombieAttack")) as ZombieAttack`？

**Q25.** 测试里的 `setZombieLevel` 为什么能改到链上 storage？`baseSlot + zombieId * 4n + 2n` 中的 4 和 2 代表什么？`findAttackTimestamp` + `setNextBlockTimestamp` 演示了 `attack` 的什么缺陷？

---

## 7. 参考答案

### Lesson 1

**A1.** `private` 只能当前合约调用，子合约 `ZombieFeeding` 就无法调用 `_createZombie`；`public` 又会让任何人都能跳过 `createRandomZombie` 的限制，直接传任意 DNA 铸造。`internal` 正好是“继承体系内可见、外部不可调用”。

**A2.** 能。`_generateRandomDna` 只读 `dnaModulus`，而它是 `constant`（编译期常量，不占 storage 槽、不是运行时状态读取）。把该函数改成 `pure` 可以通过编译。仓库标 `view` 是更宽松的选择；`view` 允许不修改状态的函数，而 `pure` 的限制更严。作为对照，`MockKitty.getKitty` 就是 `pure` 且返回常量 `genes`。（`lesson1.md` 里把这一点归因于“读取了 `dnaModulus`，所以必须 `view`”；严格说常量不算运行时状态读取，以这里的规则为准。）

**A3.** 通过自动生成的 getter：`await zombieAttack.zombies(0)`，返回字段元组。`public` 数组会生成一个同名外部函数，参数是下标。外部调用者只能走 ABI 调用这个 getter，不能像合约内部那样直接访问 storage 的 `zombies[0]`。

**A4.** 第一只不会消失，它存在于之前的交易里；本次调用在 `require` 处失败并 revert，只回滚当前调用产生的状态变化，gas 仍然要付（执行到失败点的消耗不退）。回滚范围是当前调用/交易，不是历史区块。

### Lesson 2

**A5.** 我们只需要 `getKitty` 的 ABI，不需要、也不应该把外部项目的所有实现代码搬进来；接口让调用关系更清晰，也避免不必要的外部代码依赖。`KittyInterface(_address)` 是显式类型转换：把地址当作实现该接口的合约来调用。它不检查代码是否存在；调用时如果地址无代码、函数不存在或返回数据不符合 ABI，通常会 revert 或解码失败。

**A6.** `storage` 让 `myZombie` 成为 `zombies[_zombieId]` 的引用；读取 `myZombie.dna` 直接读链上数据。如果改成 `memory`，会复制整个结构体；**在这个具体函数里只读 `myZombie.dna`，所以结果不会变**。但如果在函数内写 `myZombie.level++`，`storage` 会写回链上，`memory` 只改临时副本。`attack` 里必须用 `storage` 正是因为要写回。

**A7.** Solidity 的 `string` 没有定义 `==` 运算符，编译器会报不能应用于 `string`。代码用 `keccak256(abi.encodePacked(_species)) == keccak256(abi.encodePacked("kitty"))` 比较内容哈希。

**A8.** 10 个返回值对应 9 个逗号加一个变量；这行只取最后一个返回值 `genes`，前 9 个忽略。权限检查在 `feedAndMultiply` 内：`feedOnKitty` 对 `feedAndMultiply` 的调用是内部调用，`msg.sender` 仍是发起 `feedOnKitty` 的玩家（例如 Alice），所以 `zombieToOwner[_zombieId] == msg.sender` 仍然能正确判断。若玩家不拥有该僵尸，内部调用会 revert。

**A9.** `setKittyContractAddress` 没有 `onlyOwner`，任何人都能指向恶意合约，操纵 `getKitty` 返回值和成败；应限制为管理员并考虑检查地址有效性。`feedAndMultiply` 是 `public` 且允许任意 `_targetDna`，任何主人都可以直接指定目标 DNA 制造后代；获取特定 DNA 僵尸不再依赖 Kitty 或等 `changeDna` 的等级 20 门槛。它不修改既有僵尸的 DNA，也不偷资产，但属于设计层面的信任/游戏规则问题。`readytime` 没有：仓库只写入了它，没有在 feeding / attack 里检查冷却，因此冷却限制实际未生效。

### Lesson 3

**A10.** modifier 在函数体之前执行；`_;` 是会插入被修饰函数体的位置。等级 1 且非主人：先执行 `aboveLevel`，报 `ZombieHelper: Zombie level is too low`，函数体不会执行。等级达到 2 但不是主人：modifier 通过，进入函数体，报 `ZombieHelper: Only owner can change name`。

**A11.** `string calldata` 表示参数位于外部调用的只读输入区，不需要复制，也不能被函数修改。`memory` 则复制到可写的临时内存。`zombies[_zombieId].name = _newName;` 是把 `_newName` 的内容复制进 storage 的字符串字段，不是在修改 calldata 参数本身。

**A12.** 好处：平时只维护 `ownerZombieCount` 和 `zombieToOwner` 两个映射，铸造/转移时不必维护每个所有者的数组和下标；查询时按需计算。代价：每次查询 O(僵尸总数)，僵尸很多时变慢；而且这种“便宜查询”只在链外 `eth_call` 时对用户免费，在交易内部调用仍耗 gas。`mapping(address => uint256[])` 能直接拿到列表，但每次创建/转移都要写数组、维护顺序并防止索引不一致，storage 写入更贵、更易出 bug。memory 数组在创建时用 `new T[](n)` 固定长度；虽然可以读 `.length`，但不支持扩容，也没有 `.push()`，只能按下标赋值。

**A13.** 不是。它不修改状态；从链外通过 RPC `eth_call` 调用时，用户不发送交易，通常不支付 gas。但节点仍需执行计算；如果它被另一个写入状态的函数在交易内部调用，循环和存储读取会消耗该交易的 gas。僵尸数量越大，执行越慢/越贵。

### Lesson 4

**A14.** 0–70 共 71 个值，所以实际是 71/100。改成 `if (rand < attackVictoryProbability)`（0–69）即可得到 70/100；或者把比较阈值改成 69。两个测试 helper 里的判断也要同步改：[ZombieAttack.ts 第 50 行](../test/ZombieAttack.ts#L50) 的 `const isVictory = rand <= 70n;` 改成 `rand < 70n`，以及 [ZombieOwnership.ts 第 33 行](../test/ZombieOwnership.ts#L33) 的 `if ((rand <= 70n) === expectVictory)` 改成 `rand < 70n`，否则测试预测的胜负会和合约不一致。

**A15.** `private` 只是 Solidity 层面的访问限制，不隐藏 storage；外部工具可以按槽位读取状态。`randMod` 改成 `external` 后任何人都能主动调用它、消耗/推进 `randNonce` 并获取返回值；虽然这不能直接偷资产，但会扩大可操纵面，也没有必要暴露。`randNonce` 改成 `public` 只是公开读取，不会解决随机数可预测的问题；真正的问题在随机源，而不在可见性。

**A16.** `storage` 才能直接修改 `zombies[_zombieId]` 和 `zombies[_targetId]` 的真实字段。若误写成 `memory`：胜负计数和等级的增长只发生在临时副本里，交易结束后丢失；但赢的分支仍会调用 `feedAndMultiply`，而 `_createZombie` 会真实写入 storage，所以**子代会被创建**（子代 DNA 来自复制出来的 `enemyZombie.dna`），结果是“生了孩子，但父母战绩没变”。这是很隐蔽的 bug。

**A17.** 如果改成 `external`，合约内部不能直接 `feedAndMultiply(...)`，只能 `this.feedAndMultiply(...)`。`this.f` 是一次外部调用，`msg.sender` 会变成 `ZombieAttack` 合约自己的地址；`feedAndMultiply` 里的 `require(zombieToOwner[_zombieId] == msg.sender)` 就会失败。若保持 `public`，`attack` 和 `feedOnKitty` 都能内部调用并保留玩家为 `msg.sender`。

**A18.** 子代归 `msg.sender`，即发起 `attack` 的 Alice。整个链是 `attack -> feedAndMultiply -> _createZombie` 的内部调用，没有经过 `this.` 之类的对外调用，所以 `msg.sender` 不会改变；`_createZombie` 用 `msg.sender` 记录 `zombieToOwner` 和 `ownerZombieCount`。子代不属于被攻击/被吃的僵尸。

### Lesson 5

**A19.** `balanceOf(owner)` 查某地址持有多少 token；`ownerOf(id)` 查某个 token 的主人；`approve(operator, id)` 授权某个地址操作单个 token；`transferFrom(from, to, id)` 转移 token。标准化的钱包/市场只认这些固定名字和签名，而且需要检查权限、更新账本、发出标准事件；自定义 mapping 的 getter 名字不同、只读且没有授权语义，无法被标准工具识别。

**A20.** `override` 表示这个函数实现/覆盖了父接口或父合约声明的同名函数，编译器会核对签名。若把 `ownerOf` 拼成 `ownerof`，接口里的 `ownerOf` 就没有实现；合约要么无法部署，要么必须被标记为 `abstract`，而且标准工具仍调用原来的 `ownerOf`。`override` 让这类遗漏更早暴露。

**A21.** `approve(bob, 0)` 只改 `zombieApprovals[0] = bob` 并发出 `Approval`；不改所有者、余额，也不移动 token。它要求调用者是该 token 的 owner（本实现通过 `onlyOwnerOf`；完整 ERC721 还允许已通过 `setApprovalForAll` 获得授权的 operator，本实现没有这个扩展）。`transferFrom(alice, bob, 0)` 检查 `_from` 是当前 owner、`_to` 非零、调用者是 owner 或已授权者；通过后 `_transfer` 会把 Alice 的计数减 1、Bob 的计数加 1、`zombieToOwner[0]` 改为 Bob、清除授权并发出 `Transfer`。

**A22.** 不清除的话：Alice 曾授权 Bob；Alice 把 token 转给 Charlie 后，`zombieApprovals[0]` 仍然是 Bob。Bob 调用 `transferFrom(Charlie, Bob, 0)` 时：owner 是 Charlie（第一条通过）、接收地址非零（第二条通过）、Bob 是已授权者（第三条通过），就能把 Charlie 的 token 转走。所以所有权变更时必须清除旧授权。`_transfer` 是 `internal` 是为了让外部无法绕过 `transferFrom` 的三道检查，直接调用内部转账逻辑；外部只能通过 `transferFrom` 进入。

**A23.** 缺失：`safeTransferFrom`、`setApprovalForAll`、`getApproved`、`supportsInterface`（ERC165），以及常见的元数据 `name` / `symbol` / `tokenURI`。标准要求 `ownerOf` 对不存在的 token revert，而这里返回 `address(0)`；`balanceOf(address(0))` 在本实现返回 0，标准上也应 revert。教学实现能演示核心状态机，但还不能直接被完整的市场/钱包按完整 ERC721 对待。

### 测试与 Hardhat

**A24.** `network.create()` 创建一个带 ethers 工具箱的隔离测试网络连接；`ethers.deployContract` 用默认 signer 部署合约。每个 `beforeEach` 重新部署，保证每个用例从干净合约状态开始，互不影响。TypeScript 的 `as ZombieAttack` 只是类型断言；真正的类型来自 Hardhat 编译生成的 TypeChain 类型（`types/ethers-contracts/`），所以改合约后要先重新编译/生成类型。

**A25.** `networkHelpers.setStorageAt` 是测试节点的特权接口，直接把原始数值写进指定 storage 槽，绕过 Solidity 的访问控制。`zombies` 是 slot 0 的动态数组，元素数据区从 `keccak256(0 的 32 字节编码)` 开始；每个 `Zombie` 结构体占 4 个槽（name、dna、level+readytime 打包、win+loss 打包），`level` 在结构体内的偏移是 2，所以是 `baseSlot + zombieId * 4 + 2`。`findAttackTimestamp` 用与合约相同的公式计算不同时间戳下的哈希结果，再通过 `setNextBlockTimestamp` 让下一块使用选中的时间戳，从而强制赢或输——这说明 `attack` 的“随机数”完全由可预测/可设置的区块时间戳、调用者和 nonce 决定。

---

## 8. 动手练习

> 先写测试，再改合约；确保你能用测试证明行为。不要只改代码。

### 练习 1：把胜率改成真正的 70%

- 改 [ZombieAttack.sol:51](../contracts/ZombieAttack.sol#L51) 的边界条件（例如 `rand < attackVictoryProbability`）。
- 同步更新测试 helper 里的判断（[ZombieAttack.ts:50](../test/ZombieAttack.ts#L50) 和 [ZombieOwnership.ts:33](../test/ZombieOwnership.ts#L33)）。
- 最好再加一个专门的边界测试：找到 `rand == 70` 的时间戳，断言攻击者输。

验收：新边界测试通过；正常胜负测试仍通过。

### 练习 2：给 Kitty 地址设置加权限

- 在 `ZombieFeeding` 里加一个 owner（可以用最小实现 `address public owner; constructor() { owner = msg.sender; }` + `onlyOwner`），保护 `setKittyContractAddress`。
- 注意继承链：`ZombieFeeding` 的构造函数会在部署 `ZombieAttack`、`ZombieOwnership` 时执行。
- 增加测试：非部署者调用 `setKittyContractAddress` 应 revert；部署者可以正常设置。

验收：原有 23 个测试不被破坏（所有测试都用 `accounts[0]` 部署合约；涉及 `setKittyContractAddress` 的测试里，这个账户被命名为 Alice），新测试通过。

### 练习 3：给战斗加目标校验

- 在 `attack` 开头增加检查：目标存在（`zombieToOwner[_targetId] != address(0)`），且不能攻击自己（`_targetId != _zombieId`）。
- 为两种情况各写一个 revert 测试。

验收：错误的 `_targetId` 和自攻击都会被拒绝。

### 练习 4：补 ERC721 的“不存在 token”行为

- 让 `ownerOf` 在 token 不存在时 revert（例如 `require(zombieToOwner[_tokenId] != address(0), "ZombieOwnership: Nonexistent token")`）。
- 加测试：查询不存在的 id 应 revert。
- 进阶：再实现 `getApproved(uint256)`，并让它与 `zombieApprovals` 一致。

验收：查询不存在的 token 明确失败；现有测试仍通过。

### 练习 5（进阶）：把冷却真正用起来

- 利用已有的 `readytime`：在 feeding/attack 前检查 `block.timestamp >= zombies[_zombieId].readytime`。
- 注意：繁殖/攻击成功后是否要更新时间？这需要你先想清楚游戏规则。
- 用 `networkHelpers.time.increase(...)` 写测试验证冷却生效。

验收：未到时间时调用 revert；时间推进后可以调用。

---

## 9. 三遍复习路线

**第一遍：语法（能解释）**

- [ ] 看见 `public` / `external` / `internal` / `private`，能说出谁能调用。
- [ ] 看见 `view` / `pure`，能说出能不能读状态、能不能改状态。
- [ ] 看见 `storage` / `memory` / `calldata`，能说出生命周期和能否修改。
- [ ] 看见 `modifier`，能指出 `_;` 的插入点。
- [ ] 看见 `mapping`、`struct`、数组，能写出增删查改的写法。
- [ ] 看见 `event` / `indexed` / `emit`，能说出它们给谁使用。

**第二遍：执行（能推演）**

- [ ] 能不看注释，手推 `createRandomZombie` 的完整状态变化。
- [ ] 能解释 `feedAndMultiply` 里的 `msg.sender` 是从哪来的。
- [ ] 能推演 `attack` 胜利/失败两条分支，包括子代归谁、谁的状态变化。
- [ ] 能解释 `approve` 和 `transferFrom` 各自的读取/写入集合。
- [ ] 能解释测试里的时间戳和 storage 槽位操作为什么能“作弊”。

**第三遍：安全（能找茬）**

- [ ] 能指出 `setKittyContractAddress`、`feedAndMultiply` 的风险。
- [ ] 能说明当前伪随机为什么不可用于高价值场景。
- [ ] 能列出当前 ERC721 缺失的标准行为。
- [ ] 能指出 71% 的边界问题和未执行的冷却限制。
- [ ] 能区分“测试通过”和“合约安全”是两回事。

做完这三遍，再回到 [lesson1.md](lesson1.md) ~ [lesson5.md](lesson5.md) 看当时的问答，你会发现那些问题已经变成你能主动回答的东西。
