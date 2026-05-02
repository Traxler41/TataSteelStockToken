//SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {Test, console} from "forge-std/Test.sol";
import {TokenizedTataSteelStock} from "../../src/TokenizedTataSteelStock.sol";
import {PriceOracle} from "../../src/PriceOracle.sol";

contract TestTokenizedTataSteelStock is Test {
    TokenizedTataSteelStock tokenizedTataSteelStock;
    PriceOracle priceOracle;

    uint256 public constant INITIAL_STOCK_PRICE = 211.4e18;
    uint256 public constant STARTING_BALANCE = 100 ether;

    address USER = makeAddr("user");

    function setUp() public {
        priceOracle = new PriceOracle(INITIAL_STOCK_PRICE);
        tokenizedTataSteelStock = new TokenizedTataSteelStock();
        tokenizedTataSteelStock.setEngineAddress(address(priceOracle));

        vm.deal(USER, STARTING_BALANCE);
    }

    function testName() public view {
        assertEq(tokenizedTataSteelStock.name(), "TATA STEEL");
    }

    function testSymbol() public view {
        assertEq(tokenizedTataSteelStock.symbol(), "sTATASTEEL");
    }

    function testOwner() public view {
        assertEq(tokenizedTataSteelStock.owner(), address(this));
    }

    function testAnyoneCannotMint() public {
        vm.startPrank(USER);
        vm.expectRevert();
        tokenizedTataSteelStock.mint(USER, STARTING_BALANCE);
        vm.stopPrank();
    }
}
