// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Завдання 6. Фонд спільноти
/// @notice Поки триває голосування, учасники поповнюють фонд, пропонують проєкти й голосують.
/// Потім фонд ділиться пропорційно до голосів, але проєкт не отримує більше, ніж просив.
/// Залишок повертається тим, хто поповнював фонд, пропорційно до внесків.
contract CommunityFund {
    struct Project {
        string description;
        uint256 requested; // у wei
        address payable author;
        uint256 votes;
        uint256 allocated; // стає відомим після finalize
        bool paid;
    }

    uint256 public constant MAX_PROJECTS = 50; // щоб цикл у finalize не вичерпав газ

    uint256 public immutable votingEndsAt;
    Project[] private projects;
    mapping(address => bool) public hasVoted;
    mapping(address => uint256) public donations;
    uint256 public totalDonated;
    uint256 public totalVotes;
    uint256 public leftover;
    bool public finalized;

    event Donated(address indexed donor, uint256 amount);
    event ProjectProposed(uint256 indexed id, address indexed author, uint256 requested);
    event Voted(address indexed voter, uint256 indexed projectId);
    event Finalized(uint256 distributed, uint256 leftover);

    modifier duringVoting() {
        require(block.timestamp < votingEndsAt, unicode"Голосування завершено");
        _;
    }

    modifier afterFinalize() {
        require(finalized, unicode"Спочатку викличте finalize");
        _;
    }

    constructor(uint256 votingMinutes) {
        require(votingMinutes > 0, unicode"Вкажіть тривалість голосування");
        votingEndsAt = block.timestamp + votingMinutes * 1 minutes;
    }

    function donate() external payable duringVoting {
        require(msg.value > 0, unicode"Надішліть суму, більшу за нуль");
        donations[msg.sender] += msg.value;
        totalDonated += msg.value;
        emit Donated(msg.sender, msg.value);
    }

    function proposeProject(string calldata description, uint256 requested) external duringVoting {
        require(projects.length < MAX_PROJECTS, unicode"Забагато проєктів");
        require(bytes(description).length > 0 && requested > 0, unicode"Потрібні опис і сума");
        projects.push(Project(description, requested, payable(msg.sender), 0, 0, false));
        emit ProjectProposed(projects.length - 1, msg.sender, requested);
    }

    /// @notice Кожна адреса має один голос.
    function vote(uint256 projectId) external duringVoting {
        require(!hasVoted[msg.sender], unicode"Ви вже голосували");
        require(projectId < projects.length, unicode"Такого проєкту немає");
        hasVoted[msg.sender] = true;
        projects[projectId].votes++;
        totalVotes++;
        emit Voted(msg.sender, projectId);
    }

    /// @notice Рахує частки проєктів. Викликати може будь-хто після завершення голосування.
    function finalize() external {
        require(block.timestamp >= votingEndsAt, unicode"Голосування ще триває");
        require(!finalized, unicode"Кошти вже розподілено");
        finalized = true;

        uint256 distributed;
        if (totalVotes > 0) {
            for (uint256 i = 0; i < projects.length; i++) {
                Project storage project = projects[i];
                uint256 share = (totalDonated * project.votes) / totalVotes;
                project.allocated = share < project.requested ? share : project.requested;
                distributed += project.allocated;
            }
        }
        leftover = totalDonated - distributed;
        emit Finalized(distributed, leftover);
    }

    /// @notice Автор забирає гроші сам, тому один збій переказу не блокує решту проєктів.
    function withdraw(uint256 projectId) external afterFinalize {
        require(projectId < projects.length, unicode"Такого проєкту немає");
        Project storage project = projects[projectId];
        require(msg.sender == project.author, unicode"Це не ваш проєкт");
        require(!project.paid && project.allocated > 0, unicode"Немає коштів для виплати");

        project.paid = true;
        send(project.author, project.allocated);
    }

    /// @notice Повертає учаснику його частину залишку.
    function refund() external afterFinalize {
        uint256 amount = (leftover * donations[msg.sender]) / (totalDonated == 0 ? 1 : totalDonated);
        require(amount > 0, unicode"Немає коштів для повернення");

        donations[msg.sender] = 0;
        send(payable(msg.sender), amount);
    }

    function getProjects() external view returns (Project[] memory) {
        return projects;
    }

    function send(address payable to, uint256 amount) private {
        (bool sent, ) = to.call{value: amount}("");
        require(sent, unicode"Не вдалося переказати кошти");
    }
}
