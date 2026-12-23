// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Завдання 2. Список задач
/// @notice У кожної адреси власний список, тож чужі задачі видалити не можна.
contract TaskList {
    mapping(address => string[]) private tasks;

    function addTask(string calldata text) external {
        require(bytes(text).length > 0, unicode"Задача не може бути порожньою");
        tasks[msg.sender].push(text);
    }

    /// @notice Видаляє задачу за номером від нуля, порядок решти не змінюється.
    function removeTask(uint256 index) external {
        string[] storage list = tasks[msg.sender];
        require(index < list.length, unicode"Такої задачі немає");

        for (uint256 i = index; i + 1 < list.length; i++) {
            list[i] = list[i + 1];
        }
        list.pop();
    }

    function getTasks() external view returns (string[] memory) {
        return tasks[msg.sender];
    }
}
