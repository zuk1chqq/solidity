// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Завдання 1. Лічильник
contract Counter {
    uint256 private count;

    function increment() external {
        count += 1;
    }

    function decrement() external {
        require(count > 0, unicode"Лічильник уже дорівнює нулю");
        count -= 1;
    }

    function getCount() external view returns (uint256) {
        return count;
    }
}
