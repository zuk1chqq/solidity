// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Завдання 4. Голосування
contract Voting {
    struct Candidate {
        string name;
        uint256 votes;
    }

    Candidate[] private candidates;
    mapping(address => bool) public hasVoted;

    event Voted(address indexed voter, uint256 indexed candidateId);

    /// @param names Імена кандидатів. У Remix, наприклад: ["Олена","Іван"]
    constructor(string[] memory names) {
        require(names.length >= 2, unicode"Потрібно щонайменше два кандидати");
        for (uint256 i = 0; i < names.length; i++) {
            candidates.push(Candidate(names[i], 0));
        }
    }

    function vote(uint256 candidateId) external {
        require(!hasVoted[msg.sender], unicode"Ви вже голосували");
        require(candidateId < candidates.length, unicode"Такого кандидата немає");

        hasVoted[msg.sender] = true;
        candidates[candidateId].votes++;
        emit Voted(msg.sender, candidateId);
    }

    function getResults() external view returns (Candidate[] memory) {
        return candidates;
    }
}
