//SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {PriceOracle} from "./PriceOracle.sol";
import {TokenizedTataSteelStock} from "./TokenizedTataSteelStock.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract StockEngine is Ownable {
    PriceOracle priceOracle;
    TokenizedTataSteelStock tokenizedTataSteelStock;

    uint256 s_contractBalance = 0;
    uint256 public constant LIQUIDITY_THRESHOLD = 80;
    uint256 public constant DECIMALS = 1e18;

    mapping(address => uint256) s_amountPaid;
    mapping(address => uint256) s_stocksBought;

    error StockEngine__MustBeGreaterThanZero();
    error StockEngine__InvalidSelling();

    event StocksBought(address buyer, uint256 amountPaid);

    modifier checkAmountPaid(uint256 _amount) {
        require(_amount > 0, StockEngine__MustBeGreaterThanZero());
        _;
    }

    modifier validNumberOfStocks(uint256 _numberOfStocks) {
        require(_numberOfStocks <= s_stocksBought[msg.sender], StockEngine__InvalidSelling());
        _;
    }

    constructor(address _priceOracleAddress, address _tokenAddress) Ownable(msg.sender) {
        priceOracle = PriceOracle(_priceOracleAddress);
        tokenizedTataSteelStock = TokenizedTataSteelStock(_tokenAddress);
    }

    function healthFactor(address buyer) internal {}

    function buyStocks() public payable checkAmountPaid(msg.value) {
        s_contractBalance += msg.value;
        uint256 validAmount = getValidInvestmentAmount(msg.value);
        uint256 numberOfStocks = getNumberOfStocks(validAmount);
        s_stocksBought[msg.sender] += numberOfStocks;
        s_amountPaid[msg.sender] += msg.value;
        tokenizedTataSteelStock.mint(msg.sender, numberOfStocks);
    }

    function sellStocks(uint256 _numberOfStocks) public validNumberOfStocks(_numberOfStocks) {
        s_contractBalance -= (_numberOfStocks * getUnitStockPrice());
    }

    function getEngineAddress() public view returns (address) {
        return address(this);
    }

    function getUnitStockPrice() public view returns (uint256) {
        return priceOracle.getStockPrice();
    }

    function getNumberOfStocks(uint256 _amount) public view returns (uint256) {
        return ((_amount * DECIMALS) / getUnitStockPrice());
    }

    function getValidInvestmentAmount(uint256 _amount) public pure returns (uint256) {
        return (_amount * 80) / 100;
    }

    function getTotalAmountSpent(address _buyer) public view returns (uint256) {
        return s_amountPaid[_buyer];
    }
}
