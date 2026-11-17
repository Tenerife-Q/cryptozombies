// SPDX-License-Identifier: MIT
// 1. 开源许可证标识：现代 Solidity 必须写，MIT 表示完全开源许可

pragma solidity ^0.8.20;
// 2. 编译器版本声明：告诉编译器用 0.8.20 或更高版本的规则来编译（你的环境是 0.8.34，完全兼容）

// 3. 类似 Java / C++ 的 class，contract 就是智能合约的关键字
contract ZombieFactory {

    // 4. 事件 (Event)：以太坊上的“广播喇叭”。
    // 当链上发生某些事时，通知外部（比如前端网页）：新僵尸造好了！
    event NewZombie(uint256 indexed zombieId, string name, uint256 dna);

    // 5. 状态变量与常量 (State Variables)
    // 类似于类的成员变量，这些数据会被永久保存在区块链的分布式账本上！
    // uint256 代表“256位无符号整数”（只能存非负整数，0, 1, 2, ...）
    // constant 表示“常量”，不可修改，能省很多手续费(Gas)
    uint256 public constant dnaDigits = 16;
    uint256 public constant dnaModulus = 10 ** dnaDigits; // 10 的 16 次方，用来做取模运算
    uint32 public constant cooldownTime = 1 days; // Solidity 原生支持 1 days = 86400 秒

    // 6. 结构体 (Struct)：把多个属性打包成一个复合类型
    struct Zombie {
        string name;  // 僵尸的名字
        uint256 dna;  // 僵尸的16位基因特征码
        uint32 level;
        uint32 readytime;
        uint16 winCount;
        uint16 lossCount;
    }

    // 7. 动态数组：存放游戏中所有的僵尸
    // public 表示 Solidity 会自动帮我们生成一个查询该数组的接口
    Zombie[] public zombies;

    // 8. 映射 (Mapping)：类似 Python 的字典或 Java 的 HashMap，纯键值对结构 (Key => Value)
    // zombieToOwner[僵尸ID] = 拥有者的以太坊钱包地址
    mapping(uint256 => address) public zombieToOwner;

    // ownerZombieCount[钱包地址] = 该地址拥有的僵尸总数量
    mapping(address => uint256) public ownerZombieCount;

    // 9. 内部函数：真正的创建僵尸逻辑
    // internal 表示这个函数只能被当前合约或它的“子合约”（继承它的人）调用，外面的人不能直接调
    // memory 表示字符串参数是临时变量，函数执行完就丢弃，不需要永久存到链上（省 Gas）
    function _createZombie(string memory _name, uint256 _dna) internal {
        // 向 zombies 数组末尾添加一只新僵尸
        zombies.push(Zombie(_name, _dna, 1, uint32(block.timestamp + cooldownTime), 0, 0));

        // 刚刚 push 进去的僵尸在数组中的下标，就是这只僵尸的唯一 ID
        uint256 id = zombies.length - 1;

        // msg.sender 是以太坊系统全局变量，代表“当前正在调用这个函数的钱包地址”！
        // 记录这只僵尸归调用者所有
        zombieToOwner[id] = msg.sender;

        // 调用者拥有的僵尸数量 + 1
        ownerZombieCount[msg.sender]++;

        // 触发广播事件，告诉大家这只僵尸诞生了
        emit NewZombie(id, _name, _dna);
    }

    // 10. 私有视图函数：负责把名字字符串转换成 16 位的随机 DNA
    // private: 只有本合约内部能调用
    // view: 表示这个函数只读链上数据，不会修改链上任何状态
    function _generateRandomDna(string memory _str) private view returns (uint256) {
        // keccak256 是以太坊内置的 SHA-3 哈希算法
        // abi.encodePacked 把字符串打包成二进制字节
        // 算出哈希后强转成 uint256 大整数
        uint256 rand = uint256(keccak256(abi.encodePacked(_str)));

        // 用这个大整数除以 10^16 取余数，保证结果永远只有 16 位！
        return rand % dnaModulus;
    }

    // 11. 公开函数：玩家调用的“免费领养第一只随机僵尸”接口
    // public 表示任何人、任何外部钱包都可以发起交易调用它
    function createRandomZombie(string memory _name) public {
        // require 是 Solidity 最核心的拦截校验语句：
        // 语法是 require(条件, "不满足时的报错信息")。如果不满足，整笔交易回滚（Revert），什么都不改变！
        require(ownerZombieCount[msg.sender] == 0, "ZombieFactory: player already has a zombie");

        // 根据名字计算随机 DNA
        uint256 randDna = _generateRandomDna(_name);

        // 调用刚才写好的内部函数，铸造这只僵尸
        _createZombie(_name, randDna);
    }
}

/*

pragma solidity ^0.8.20;

contract ZombieFactory {
    event NewZombie(uint256 indexed zombieId, string name, uint256 dna);

    uint256 public constant dnaDigits = 16;
    uint256 public constant dnaModulus = 10 ** dnaDigits;

    struct Zombie {
        string name;
        uint256 dna;
    }

    Zombie[] public zombies;

    mapping(uint256 => address) public zombieToOwner;
    mapping(address => uint256) public ownerZombieCount;

    function _createZombie(string memory _name, uint256 _dna) internal {
        zombies.push(Zombie(_name, _dna));
        uint256 id = zombies.length - 1;
        zombieToOwner[id] = msg.sender;
        ownerZombieCount[msg.sender]++;
        emit NewZombie(id, _name, _dna);
    }

    function _generateRandomDna(string memory _str) private view returns (uint256) {
        uint256 rand = uint256(keccak256(abi.encodePacked(_str)));
        return rand % dnaModulus;
    }

    function createRandomZombie(string memory _name) public {
        require(ownerZombieCount[msg.sender] == 0, "ZombieFactory: player already has zombie");
        uint256 randDna = _generateRandomDna(_name);
        _createZombie(_name, randDna);
    }
}
*/