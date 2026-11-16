// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract MockKitty {
    uint256 public constant genes = 9876543210123456;

    function getKitty(uint256)
        external
        pure
        returns (
            bool,
            bool,
            uint256,
            uint256,
            uint256,
            uint256,
            uint256,
            uint256,
            uint256,
            uint256
        )
    {
        return (false, true, 0, 0, 0, 0, 0, 0, 0, genes);
    }
}
