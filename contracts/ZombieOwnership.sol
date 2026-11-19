// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// 1. 引入并继承阶段 4 的 ZombieAttack
import "./ZombieAttack.sol";

// 2. ERC721 官方核心接口定义
interface IERC721 {
    event Transfer(address indexed _from, address indexed _to, uint256 indexed _tokenId);
    event Approval(address indexed _owner, address indexed _approved, uint256 indexed _tokenId);

    function balanceOf(address _owner) external view returns (uint256);
    function ownerOf(uint256 _tokenId) external view returns (address);
    function transferFrom(address _from, address _to, uint256 _tokenId) external;
    function approve(address _approved, uint256 _tokenId) external;
}

// 3. 继承 ZombieAttack，并实现 IERC721 接口规范
contract ZombieOwnership is ZombieAttack, IERC721 {

    // 4. 授权记录账本：zombieApprovals[僵尸ID] = 被授权人的钱包地址
    mapping(uint256 => address) public zombieApprovals;

    // 【TODO 1：查询某个地址名下的僵尸总资产（balanceOf）】
    // 逻辑：直接返回爷爷合约里维护的 ownerZombieCount[_owner] 计数即可
    function balanceOf(address _owner) external view override returns (uint256) {
        /* TODO: 返回 ownerZombieCount[_owner] */
        return ownerZombieCount[_owner];
    }

    // 【TODO 2：查询某只特定僵尸归谁所有（ownerOf）】
    // 逻辑：直接返回爷爷合约里的映射 zombieToOwner[_tokenId] 即可
    function ownerOf(uint256 _tokenId) external view override returns (address) {
        /* TODO: 返回 zombieToOwner[_tokenId] */
        return zombieToOwner[_tokenId];
    }

    // 【TODO 3：内部核心转账函数（_transfer）】
    // 纯粹的账本状态修改与所有权交接，只能被内部调用（private 或 internal）
    function _transfer(address _from, address _to, uint256 _tokenId) internal {
        // a. 接收方僵尸计数 + 1
        ownerZombieCount[_to]++;
        // b. 发送方僵尸计数 - 1
        ownerZombieCount[_from]--;
        // c. 将该僵尸的所有权地址变更为新主人 _to
        zombieToOwner[_tokenId] = _to;

        // d. 安全清零：转账完成后，清除该僵尸之前的任何第三方授权
        delete zombieApprovals[_tokenId];

        // e. 广播 ERC721 标准的 Transfer 事件
        emit Transfer(_from, _to, _tokenId);
    }

    // 【TODO 4：第三方授权函数（approve）】
    // 只有僵尸的主人有权授权给第三方（挂载 onlyOwnerOf(_tokenId) 修饰符）
    function approve(address _approved, uint256 _tokenId) 
        external 
        override 
        onlyOwnerOf(_tokenId) 
    {
        // a. 在账本中记录：该僵尸已授权给 _approved 地址
        zombieApprovals[_tokenId] = _approved;
        // b. 广播 ERC721 标准的 Approval 事件
        emit Approval(msg.sender, _approved, _tokenId);
    }

    // 【TODO 5：执行转账函数（transferFrom）】
    // 核心安全校验：调用者（msg.sender）必须是【当前主人】或者【已被授权的人】！
    function transferFrom(address _from, address _to, uint256 _tokenId) 
        external 
        override 
    {
        // a. 门禁检查：验证 _tokenId 当前确实归 _from 所有
        require(zombieToOwner[_tokenId] == _from, "ZombieOwnership: Transfer from incorrect owner");
        // b. 门禁检查：目标地址不能是 0 地址（不能烧毁到黑洞）
        require(_to != address(0), "ZombieOwnership: Transfer to zero address");

        // c. 核心权限门禁：
        // 允许发起这笔转账的，只能是【主人自己】或者【被授权的第三方】
        // 提示：require(zombieToOwner[_tokenId] == msg.sender || zombieApprovals[_tokenId] == msg.sender, "ZombieOwnership: Not authorized");
        /* TODO: 编写权限检查 require */
        require(zombieToOwner[_tokenId] == msg.sender || zombieApprovals[_tokenId] == msg.sender, "ZombieOwnership: Not authorized");


        // d. 调用内部 _transfer 函数完成真正的转账交接
        /* TODO: 调用 _transfer(_from, _to, _tokenId); */
        _transfer(_from, _to, _tokenId);
    }
}


// pragma solidity ^0.8.20;
// import "./ZombieAttack.sol";

// interface IERC721 {
//     event Transfer(address indexed _from, address indexed _to, uint256 indexed _tokenId);
//     event Approval(address indexed _owner, adress indexed _approvad, uint256 indexed _tokenId);

//     function balanceOf(address _owner) external view returns (uint256);
//     function ownerOf(uint256 _tokenId) external view returns (address);
//     function transferFrom(address _from, address _to, uint256 _tokenId) external;
//     function approve(address _approved, uint256 _tokenId) external;
// }

// contract ZombieOwnership is ZombieAttack, IERC721 {
//     mapping(uint256 => address) public zombieApprovals;

//     function balanceOf(address _owner) external view override returns (uint256) {
//         return ownerZombieCount[_owner];
//     }

//     function ownerOf(uint256 _tokenId) external view override returns (address) {
//         return zombieToOwner[_tokenId];
//     }

//     function _transfer(address _from, address _to, uint256 _tokenId) internal {
//         ownerZombieCount[_to]++;
//         ownerZombieCount[_from]--;
//         zombieToOwner[_tokenId] = _to;
//         delete zombieApprovals[_tokenId];
//         emit Transfer(_from, _to, _tokenId);
//     }

//     function approve(address _approved, uint256 _tokenId) external override onlyOwnerOf(_tokenId) {
//         zombieApprovals[_tokenId] = _approved;
//         emit Approval(msg,sender, _approved, _tokenId);
//     }

//     function transferFrom(address _from, address _to, uint256 _tokenId) external override {
//         require(zombieToOwner[_tokenId] == _from, "ZombieOwnership: Transfer from incorrect owner");
//         require(_to != address(0), "ZombieOwnership: Transfer to zero address");
//         require(zombieToOwner[_tokenId] == msg.sender || zombieApprovals[_tokenId] == msg.sender, "ZombieOwnership: Not authorized");
//         _transfer(_from, _to, _tokenId);
//     }
// }