// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// 1. 引入并继承第三阶段的 ZombieHelper
import "./ZombieHelper.sol";

contract ZombieAttack is ZombieHelper {
    // 2. 状态变量
    // randNonce 是一个计数器，每次生成随机数后自增 1，确保下次哈希输入不同
    uint256 private randNonce = 0;
    // 设定攻击方基础胜率为 70%
    uint256 public constant attackVictoryProbability = 70;

    // 【TODO 1：通用所有权校验修饰符】
    // 门卫检查：调用者（msg.sender）必须是 _zombieId 的拥有者
    // 提示：require(msg.sender == zombieToOwner[_zombieId], "ZombieAttack: Not your zombie");
    // 不要忘了最后的 _; 执行槽
    modifier onlyOwnerOf(uint256 _zombieId) {
        require(msg.sender == zombieToOwner[_zombieId], "ZombieAttack: Not your zombie");
        _;
    }

    // 【TODO 2：伪随机数生成器】
    // 接收一个取模上限 _modulus，返回 0 到 _modulus - 1 之间的数字
    // 核心算法提示：
    // 1. randNonce++;
    // 2. uint256 rand = uint256(keccak256(abi.encodePacked(block.timestamp, msg.sender, randNonce)));
    // 3. return rand % _modulus;
    function randMod(uint256 _modulus) internal returns (uint256) {
        randNonce++;
        uint256 rand = uint256(keccak256(abi.encodePacked(block.timestamp, msg.sender, randNonce)));
        return rand % _modulus;
    }

    // 【TODO 3：核心战斗函数】
    // 攻击方僵尸（_zombieId）主动挑战防守方僵尸（_targetId）
    // 权限要求：挂载 onlyOwnerOf(_zombieId)，确保玩家只能指挥自己的僵尸！
    function attack(uint256 _zombieId, uint256 _targetId) 
        external 
        onlyOwnerOf(_zombieId) 
    {
        // 1. 获取攻防双方的 storage 结构体指针引用
        Zombie storage myZombie = zombies[_zombieId];
        Zombie storage enemyZombie = zombies[_targetId];

        // 2. 生成一个 0 到 99 的随机数判断胜负
        uint256 rand = randMod(100);

        // 3. 攻防胜负判定逻辑
        // 如果 rand <= attackVictoryProbability (即 70% 的胜率范围)，则攻击方胜利！
        if (rand <= attackVictoryProbability) {
            // 【胜者结算】：
            // a. myZombie.winCount 增加 1
            // b. myZombie.level 增加 1（升级啦！）
            // c. enemyZombie.lossCount 增加 1
            myZombie.winCount++;
            myZombie.level++;
            enemyZombie.lossCount++;


            // 【击杀感染繁殖】：
            // 战胜后，调用继承来的 feedAndMultiply 函数！
            // 传入自己的 ID (_zombieId)、敌人的 DNA (enemyZombie.dna)、物种类型传 "zombie"
            feedAndMultiply(_zombieId, enemyZombie.dna, "zombie");
        } else {
            // 【败者结算】：
            // a. myZombie.lossCount 增加 1
            // b. enemyZombie.winCount 增加 1
            myZombie.lossCount++;
            enemyZombie.winCount++;

        }
    }
}


// pragma solidity ^0.8.20;
// import "./ZombieFactory.sol";

// contract ZombieAttack is ZombieFactory {
//     uint256 private randNonce = 0;
//     uint256 public constant attackVictoryProbability = 70;

//     modifier onlyOwnerOf(uint256 _zombieId) {
//         require(msg.sender == zombieToOwner[_zombieId], "ZombieAttack: Not your zombie");
//         _;
//     }

//     function randMod(uint256 _modulus) internal returns (uint256) {
//         randNonce++;
//         uint256 rand = uint256(keccak256(abi.encodePacked(block.timestamp, msg.sender, randNonce)));
//         return rand % _modulus;
//     }

//     function attack(uint256 _zombieId, uint256 _targetId) external onlyOwnerOf(_zombieId) {
//         Zombie storage myZombie = zombies[_zombieId];
//         Zombie storage enemyZombie = zombies[_targetId];

//         uint256 rand = randMod(100);

//         if (rand <= attackVictoryProbability) {
//             myZombie.winCount++;
//             myZombie.level++;
//             enemyZombie.lossCount++;

//             feedAndMultiply(_zombieId, enemyZombie.dna, "zombie");
//         } else {
//             myZombie.lossCount++;
//             enemyZombie.winCount++;
//         }
//     }
// }