//SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {Test, console} from "forge-std/Test.sol";
import {PriceOracle} from "../../src/PriceOracle.sol";

contract TestPriceOracle is Test {
    PriceOracle priceOracle;

    address USER = makeAddr("user");

    uint256 public constant STARTING_BALANCE = 100 ether;
    uint256 public constant BROKEN_FUND_AMOUNT = 19 ether;
    uint256 public constant FUND_AMOUNT = 22 ether;
    uint256 public constant WITHDRAW_AMOUNT = 5 ether;
    uint256 public constant INITIAL_STOCK_VALUE = 211.4e18;

    function setUp() public {
        priceOracle = new PriceOracle(INITIAL_STOCK_VALUE);
        vm.deal(USER, STARTING_BALANCE);
    }

    function testOwner() public view {
        assertEq(priceOracle.owner(), address(this));
    }

    function testPauseFunction() public {
        vm.startPrank(USER);
        vm.expectRevert();
        priceOracle.stakeAssets{value: FUND_AMOUNT}();
        vm.stopPrank();
    }

    function testUnpauseFunction() public {
        priceOracle.unpause();

        vm.startPrank(USER);
        priceOracle.stakeAssets{value: FUND_AMOUNT}();
        vm.stopPrank();
    }

    function testInvalidEntry() public {
        priceOracle.unpause();

        vm.startPrank(USER);
        vm.expectRevert();
        priceOracle.stakeAssets{value: BROKEN_FUND_AMOUNT}();
        vm.stopPrank();
    }

    function testValidEntry() public {
        priceOracle.unpause();

        vm.startPrank(USER);
        priceOracle.stakeAssets{value: FUND_AMOUNT}();
        vm.stopPrank();

        assertEq(priceOracle.getStakedAssets(USER), FUND_AMOUNT);
    }

    function testRedeemAssets() public {
        priceOracle.unpause();

        vm.startPrank(USER);
        priceOracle.stakeAssets{value: FUND_AMOUNT}();
        priceOracle.redeemAssets(WITHDRAW_AMOUNT);
        vm.stopPrank();

        assertEq(priceOracle.getStakedAssets(USER), (FUND_AMOUNT - WITHDRAW_AMOUNT));
    }
}
