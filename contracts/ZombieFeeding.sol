// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// 1. 引入上一节写的工厂合约
import "./ZombieFactory.sol";

// 2. 定义外部加密猫合约的接口（Interface）
// 接口就像一份协议：我们不需要知道加密猫合约内部怎么实现，只需声明它的函数签名
interface KittyInterface {
    function getKitty(uint256 _id) external view returns (
        bool isGestating,
        bool isReady,
        uint256 cooldownIndex,
        uint256 nextActionAt,
        uint256 siringWithId,
        uint256 birthTime,
        uint256 matronId,
        uint256 sireId,
        uint256 generation,
        uint256 genes
    );
}

// 3. 使用 is 关键字实现继承：ZombieFeeding 继承 ZombieFactory
contract ZombieFeeding is ZombieFactory {

    // 存储外部加密猫合约的接口实例
    KittyInterface public kittyContract;

    // 允许合约管理者设置外部加密猫合约的部署地址
    function setKittyContractAddress(address _address) external {
        kittyContract = KittyInterface(_address);
    }

    // 4. 核心进食函数：僵尸吃掉目标，融合基因诞生新僵尸
    function feedAndMultiply(
        uint256 _zombieId, 
        uint256 _targetDna, 
        string memory _species
    ) public {
        // 【TODO 1：身份核验】
        // 门卫检查：调用者（msg.sender）必须是这只僵尸的主人（zombieToOwner[_zombieId]）
        // 提示：使用 require 语句，如果不满足提示 "ZombieFeeding: Only owner can feed this zombie"
        require(zombieToOwner[_zombieId] == msg.sender, "ZombieFeeding: Only owner can feed this zombie");


        // 【TODO 2：获取 storage 引用指针】
        // 声明一个 Zombie 类型的局部变量，名字叫 myZombie
        // 关键点：位置必须写 storage！这样它直接指向区块链上 zombies[_zombieId] 那只真实的僵尸
        Zombie storage myZombie = zombies[_zombieId];


        // 【TODO 3：DNA 混合算法】
        // 如果目标 DNA 大于 16 位，先对 dnaModulus 取模截断
        _targetDna = _targetDna % dnaModulus;
        // 计算新 DNA：取自己的 DNA（myZombie.dna）和目标 DNA 的平均数
        uint256 newDna = (myZombie.dna + _targetDna) / 2;

        // 【TODO 4：物种特殊基因彩蛋（猫咪基因）】
        // 判断传入的 _species 字符串是不是 "kitty"
        // 提示：Solidity 不能直接用字符串 == 比对，必须用 keccak256(abi.encodePacked(...)) 算哈希比对
        if (keccak256(abi.encodePacked(_species)) == keccak256(abi.encodePacked("kitty"))) {
            // 如果是猫，把新 DNA 的最后两位数字换成 99（比如 123456 变成 123499）
            // 公式：newDna - (newDna % 100) + 99;
            newDna = newDna - (newDna % 100) + 99;
        }

        // 【TODO 5：创造新僵尸】
        // 调用父合约的内部函数 _createZombie，名字叫 "NoName"，DNA 传 newDna
        _createZombie("NoName", newDna);
    }

    // 5. 猎食加密猫入口
    function feedOnKitty(uint256 _zombieId, uint256 _kittyId) public {
        uint256 kittyDna;

        // 【TODO 6：跨合约调用与多返回值解构】
        // 调用 kittyContract.getKitty(_kittyId)，它返回 10 个参数，我们只要最后一个 genes（基因）！
        // 提示语法：(,,,,,,,,,kittyDna) = kittyContract.getKitty(_kittyId);
        (,,,,,,,,,kittyDna) = kittyContract.getKitty(_kittyId);


        // 【TODO 7：触发进食】
        // 调用上面的 feedAndMultiply，传入 _zombieId, kittyDna, 以及物种名称 "kitty"
        feedAndMultiply(_zombieId, kittyDna, "kitty");
    }
}



// pragma solidity ^0.8.20;
// import "./ZombieFactory.sol";

// interface KittyInterface {
//     function getKitty(uint256 _id) external view returns (
//         bool isGestating,
//         bool isReady,
//         uint256 cooldownIndex,
//         uint256 nextActionAt,
//         uint256 siringWithId,
//         uint256 birthtime,
//         uint256 matronId,
//         uint256 sireId,
//         uint256 generation,
//         uint256 genes
//     );
// }

// contract ZombieFeeding is Zombiefactory {
//     KittyInterface public kittyContract;
//     function setKittyContractAddress(address _address) external {
//         kittyContract = KittyInterface(_address);
//     }
//     function feedAndMultiply(uint256 _zombieId, uint256 _targetDna, string memory _species) public {
//         require(zombieToOwner[_zombieId] == msg.sender, "ZombieFeeding: Only owner can feed this zombie");
//         Zombie storage myZombie = zombies[_zombieId];
//         _targetDna = _targetDna % dnaModulus;
//         uint256 newDna = (myZombie.dna + _targetDna) / 2;
//         if (keccak256(abi.encodPacked(_species)) == keccak256(abi.encodePacked("kitty"))) {
//             newDna = newDna - (newDna % 100) + 99;
//         }
//         _createZombie("NoName", newDna);
//     }
// }

// function feedOnKitty(uint256 _zombieId, uint256 _kittyId) public {
//     uint256 kittyDna;
//     (,,,,,,,,,kittyDna) = kittyContract.getKitty(_kittyId);
//     feedAndMultiply(_zombieId, kittyDna, "kitty");
// }