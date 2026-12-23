// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Завдання 5. Підписка на послугу
contract Subscription {
    address public immutable admin;
    uint256 public immutable period; // тривалість підписки в секундах
    uint256 public price; // у wei

    mapping(address => uint256) public expiresAt;

    event Subscribed(address indexed user, uint256 expiresAt);
    event PriceChanged(uint256 newPrice);

    modifier onlyAdmin() {
        require(msg.sender == admin, unicode"Доступно лише адміністратору");
        _;
    }

    /// @param initialPrice Вартість у wei
    /// @param periodInDays Тривалість підписки в днях
    constructor(uint256 initialPrice, uint256 periodInDays) {
        require(initialPrice > 0 && periodInDays > 0, unicode"Вартість і період мають бути більшими за нуль");
        admin = msg.sender;
        price = initialPrice;
        period = periodInDays * 1 days;
    }

    /// @notice Оформлює підписку, а якщо вона ще діє, продовжує її.
    function subscribe() external payable {
        require(msg.value == price, unicode"Надішліть суму, яка дорівнює вартості підписки");

        uint256 start = isActive(msg.sender) ? expiresAt[msg.sender] : block.timestamp;
        expiresAt[msg.sender] = start + period;
        emit Subscribed(msg.sender, expiresAt[msg.sender]);
    }

    function isActive(address user) public view returns (bool) {
        return expiresAt[user] > block.timestamp;
    }

    function setPrice(uint256 newPrice) external onlyAdmin {
        require(newPrice > 0, unicode"Вартість має бути більшою за нуль");
        price = newPrice;
        emit PriceChanged(newPrice);
    }

    function withdraw() external onlyAdmin {
        (bool sent, ) = payable(admin).call{value: address(this).balance}("");
        require(sent, unicode"Не вдалося вивести кошти");
    }
}
