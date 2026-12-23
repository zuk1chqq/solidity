// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Завдання 3. Магазин
contract Store {
    struct Product {
        uint256 id;
        string name;
        uint256 price; // у wei
        address payable seller;
        address buyer; // нульова адреса, доки товар не куплено
    }

    Product[] private products;

    event ProductAdded(uint256 indexed id, string name, uint256 price);
    event ProductSold(uint256 indexed id, address indexed buyer);

    function addProduct(string calldata name, uint256 price) external {
        require(bytes(name).length > 0, unicode"Вкажіть назву");
        require(price > 0, unicode"Ціна має бути більшою за нуль");

        uint256 id = products.length;
        products.push(Product(id, name, price, payable(msg.sender), address(0)));
        emit ProductAdded(id, name, price);
    }

    function buyProduct(uint256 id) external payable {
        require(id < products.length, unicode"Такого товару немає");
        Product storage product = products[id];
        require(product.buyer == address(0), unicode"Товар уже продано");
        require(msg.value == product.price, unicode"Надішліть суму, яка дорівнює ціні");

        // Спочатку змінюємо стан, потім переказуємо гроші: захист від повторного входу
        product.buyer = msg.sender;
        (bool sent, ) = product.seller.call{value: msg.value}("");
        require(sent, unicode"Не вдалося переказати гроші продавцю");
        emit ProductSold(id, msg.sender);
    }

    /// @notice Повертає лише товари, які ще не куплено.
    function getAvailableProducts() external view returns (Product[] memory) {
        uint256 count;
        for (uint256 i = 0; i < products.length; i++) {
            if (products[i].buyer == address(0)) count++;
        }

        Product[] memory available = new Product[](count);
        uint256 next;
        for (uint256 i = 0; i < products.length; i++) {
            if (products[i].buyer == address(0)) available[next++] = products[i];
        }
        return available;
    }
}
