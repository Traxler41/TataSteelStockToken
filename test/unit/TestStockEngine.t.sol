//SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {Test, console} from "forge-std/Test.sol";
import {StockEngine} from "../../src/StockEngine.sol";
import {PriceOracle} from "../../src/PriceOracle.sol";
import {TokenizedTataSteelStock} from "../../src/TokenizedTataSteelStock.sol";

contract TestStockEngine is Test {
    StockEngine stockEngine;
    PriceOracle priceOracle;
    TokenizedTataSteelStock tokenizedTataSteelStock;

    address USER = makeAddr("user");

    uint256 public constant INITIAL_STOCK_PRICE = 2 ether;
    uint256 public constant STARTING_BALANCE = 100 ether;
    uint256 public constant INVESTMENT_AMOUNT = 5 ether;

    function setUp() public {
        tokenizedTataSteelStock = new TokenizedTataSteelStock();
        priceOracle = new PriceOracle(INITIAL_STOCK_PRICE);
        stockEngine = new StockEngine(address(priceOracle), address(tokenizedTataSteelStock));
        tokenizedTataSteelStock.setEngineAddress(address(stockEngine));

        vm.deal(USER, STARTING_BALANCE);
    }

    function testOwner() public view {
        assertEq(stockEngine.owner(), address(this));
    }

    function testUnitStockPrice() public view {
        assertEq(stockEngine.getUnitStockPrice(), INITIAL_STOCK_PRICE);
    }

    function testCanBuyStocks() public {
        vm.startPrank(USER);
        stockEngine.buyStocks{value: INVESTMENT_AMOUNT}();
        vm.stopPrank();

        console.log("Number of Stocks bought =", tokenizedTataSteelStock.balanceOf(USER));
        console.log("Valid Amount spent =", stockEngine.getValidInvestmentAmount(INVESTMENT_AMOUNT));
        console.log("Total Amount spent =", stockEngine.getTotalAmountSpent(USER));

        assertGt(tokenizedTataSteelStock.balanceOf(USER), 1e18);
    }
}
