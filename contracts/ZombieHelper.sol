// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./ZombieFeeding.sol";

// 继承 ZombieFeeding
contract ZombieHelper is ZombieFeeding {

    // 【TODO 1：带参数的自定义修饰符 Modifier】
    // 作用：拦截等级不够的僵尸。要求僵尸的 level 必须 >= _level
    // 语法提示：
    // modifier aboveLevel(uint256 _level, uint256 _zombieId) {
    //     require(zombies[_zombieId].level >= _level, "ZombieHelper: Zombie level is too low");
    //     _; // 👈 这个下划线代表“验证通过后，继续执行原函数的代码”
    // }
    /* TODO: 编写 aboveLevel 修饰符 */
    modifier aboveLevel(uint256 _level, uint256 _zombieId) {
        require(zombies[_zombieId].level >= _level, "ZombieHelper: Zombie level is too low");
        _;
    }


    // 【TODO 2：改名特权函数】
    // 必须满足：只有主人能改（msg.sender == zombieToOwner[_zombieId]），且等级达到 2 级以上！
    // 提示：修饰符直接挂在 external 后面：external aboveLevel(2, _zombieId)
    function changeName(uint256 _zombieId, string calldata _newName) 
        external 
        /* TODO: 挂载 aboveLevel 修饰符 */
        aboveLevel(2, _zombieId)
    {
        // 门卫检查：必须是主人
        require(zombieToOwner[_zombieId] == msg.sender, "ZombieHelper: Only owner can change name");
        // 修改名字（直接修改链上 storage）
        zombies[_zombieId].name = _newName;
    }

    // 【TODO 3：自定义基因特权函数】
    // 必须满足：只有主人能改，且等级达到 20 级以上！
    function changeDna(uint256 _zombieId, uint256 _newDna) 
        external 
        /* TODO: 挂载 aboveLevel 修饰符 */
        aboveLevel(20, _zombieId)
    {
        require(zombieToOwner[_zombieId] == msg.sender, "ZombieHelper: Only owner can change DNA");
        zombies[_zombieId].dna = _newDna;
    }

    // 【TODO 4：提取某个玩家的所有僵尸 ID 列表】
    // 这是一个只读函数，不在链上花钱，但在内存中用 for 循环组装数据
    function getZombiesByOwner(address _owner) external view returns (uint256[] memory) {
        // 1. 在 memory 里开辟一个固定长度的数组，长度刚好等于该玩家拥有的僵尸总数
        uint256[] memory result = new uint256[](ownerZombieCount[_owner]);
        uint256 counter = 0;

        // 2. 遍历全局所有僵尸，找出属于 _owner 的僵尸 ID
        for (uint256 i = 0; i < zombies.length; i++) {
            if (zombieToOwner[i] == _owner) {
                result[counter] = i;
                counter++;
            }
        }
        return result;
    }
}

// pragma solidity ^0.8.20;
// import "./ZombieFeeding.sol";

// contract ZombieHelper is ZombieFeeding {
//     modifier aboveLevel(uint256 _level, uint256 _zombieId) {
//         require(zombies[_zombieId].level >= _level, "ZombieHelper: Zombie level is too low");
//         _;
//     }

//     function changeName(uint256 _zombieId, string calldata _newName) external aboveLevel(2, _zombieId) {
//         require(zombieToOwner[_zombieId] == msg.sender, "ZombieHelper: Only owner can change name");
//         zombies[_zombieId].name = _newName;
//     }

//     function changeDna(uint256 _zombieId, uint256 _newDna) external aboveLevel(20, _zombieId) {
//         require(zombieToOwner[_zombieId] == msg.sender, "ZombieHelper: Only owner can change DNA");
//         zombies[_zombieId].dna = _newDna;
//     }

//     function getZombiesByOwner(address _owner) external view returns (uint256[] memory) {
//         uint256[] memory result = new uint256[](ownerZombieCount[_owner]);
//         uint256 count = 0;
//         for (uint256 i = 0; i < zombies.length; i++) {
//             if(zombieToOwner[i] == _owner) {
//                 result[count] = i;
//                 count++;
//             }
//         }
//         return result;
//     }
// }