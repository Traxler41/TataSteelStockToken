//SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {PriceConverter} from "./PriceConverter.sol";

contract PriceOracle is Ownable, ReentrancyGuard, Pausable {
    using PriceConverter as uint256;
    struct Submissions {
        address staker;
        uint256 price;
    }

    struct Round {
        uint256 id;
        uint256 startTime;
        uint256 endTime;
        bool finalized;
        uint256 median;
        Submissions[] submissions;
    }

    uint256[] s_prices;
    uint256 s_stakerCounter = 0;
    uint256 s_entryFee = 20 ether;
    uint256 public s_contractBalance;
    uint256 public s_tataSteelStockPrice;
    uint256 public s_currentRoundId;

    mapping(uint256 => address) s_idToAddress;
    mapping(address => uint256) s_addressToId;
    mapping(address => uint256) s_amountStaked;
    mapping(address => bool) s_validStaker;
    mapping(address => bool) s_blacklistedStaker;
    mapping(uint256 => Round) public s_rounds;
    mapping(uint256 => mapping(address => bool)) public s_hasSubmitted;
    mapping(address => uint256) public s_badCount;

    address[] s_whiteList;

    error PriceOracle__NotMinimumBalance();
    error PriceOracle__NotStaker(address _staker);
    error PriceOracle__NotOwner();
    error PriceOracle__InvalidRedeem();
    error PriceOracle__TransactionPaused();
    error PriceOracle__TransferFailed();
    error PriceOracle__BlacklistedStaker(address _staker);
    error PriceOracle__CannotBlacklistOwner();
    error PriceOracle__RoundNotActive();
    error PriceOracle__PriceAlreadySubmitted();
    error PriceOracle__RoundsStillActive();

    event AssetsStaked(address staker, uint256 amount);
    event AssetsRedeemed(address redeemer, uint256 amount);
    event PriceSubmitted(address staker, uint256 amount);

    modifier mustBeGreaterThanValidAmount(uint256 _amount) {
        require(_amount >= s_entryFee, PriceOracle__NotMinimumBalance());
        _;
    }

    modifier mustBeAValidStaker(address _staker) {
        require(s_validStaker[_staker], PriceOracle__NotStaker(_staker));
        _;
    }

    modifier checkValidRedeemAmount(uint256 _amount) {
        require(s_amountStaked[msg.sender] >= _amount, PriceOracle__InvalidRedeem());
        _;
    }

    modifier notBlacklisted(address _staker) {
        require(!s_blacklistedStaker[_staker], PriceOracle__BlacklistedStaker(_staker));
        _;
    }

    constructor(uint256 _initialStockPrice) Ownable(msg.sender) {
        pause();
        s_tataSteelStockPrice = _initialStockPrice;
    }

    function _transfer(uint256 _amount, address _receiver) internal {
        (bool success,) = _receiver.call{value: _amount}("");
        require(success, PriceOracle__TransferFailed());
    }

    function _updatePrice(uint256 _price) internal {
        s_tataSteelStockPrice = _price;
    }

    function _getMedian(uint256[] memory arr) internal pure returns (uint256) {
        uint256 n = arr.length;
        require(n > 0, "No Data");

        if (n % 2 == 1) {
            return _quickSelect(arr, 0, n - 1, n / 2);
        } else {
            uint256 a = _quickSelect(arr, 0, n - 1, n / 2);
            uint256 b = _quickSelect(arr, 0, n - 1, (n / 2) - 1);
            return ((a + b) / 2);
        }
    }

    function _quickSelect(uint256[] memory arr, uint256 left, uint256 right, uint256 k)
        internal
        pure
        returns (uint256)
    {
        while (true) {
            if (left == right) return arr[left];

            uint256 pivotIndex = _partition(arr, left, right);

            if (k == pivotIndex) return arr[k];
            else if (k < pivotIndex) right = pivotIndex - 1;
            else left = pivotIndex + 1;
        }
    }

    function _partition(uint256[] memory arr, uint256 left, uint256 right) internal pure returns (uint256) {
        uint256 pivot = arr[right];
        uint256 i = left;

        for (uint256 j = left; j < right; j++) {
            if (arr[j] < pivot) {
                (arr[i], arr[j]) = (arr[j], arr[i]);
                i++;
            }
        }

        (arr[i], arr[right]) = (arr[right], arr[i]);
        return i;
    }

    function _processRewardsAndSlashing(Round storage r) internal {
        uint256 median = r.median;

        for (uint256 i = 0; i < r.submissions.length; i++) {
            Submissions memory sub = r.submissions[i];

            uint256 deviation = _getDeviation(sub.price, median);

            if (deviation > 5) {
                _slash(sub.staker);
            } else {
                _reward(sub.staker);
            }
        }
    }

    function _getDeviation(uint256 price, uint256 median) internal pure returns (uint256) {
        if (price > median) {
            return ((price - median) * 100) / median;
        } else {
            return ((median - price) * 100) / median;
        }
    }

    function _slash(address staker) internal {
        uint256 penalty = s_amountStaked[staker] / 10;

        s_amountStaked[staker] -= penalty;
        s_contractBalance -= penalty;

        s_badCount[staker]++;

        if (s_badCount[staker] >= 5) {
            s_blacklistedStaker[staker] = true;
        }
    }

    function _reward(address staker) internal {
        uint256 reward = 0.01 ether;

        if (address(this).balance >= reward) {
            (bool success,) = staker.call{value: reward}("");
            require(success, "Reward Failed");
        }
    }

    function pause() public onlyOwner {
        _pause();
    }

    function unpause() public onlyOwner {
        _unpause();
    }

    function removeStaker(address _staker) public onlyOwner {
        require(_staker != owner(), PriceOracle__CannotBlacklistOwner());
        s_blacklistedStaker[_staker] = true;
    }

    function startRound(uint256 _duration) external onlyOwner {
        s_currentRoundId++;

        Round storage r = s_rounds[s_currentRoundId];
        r.id = s_currentRoundId;
        r.startTime = block.timestamp;
        r.endTime = block.timestamp + _duration;
    }

    function stakeAssets()
        public
        payable
        mustBeGreaterThanValidAmount(msg.value)
        notBlacklisted(msg.sender)
        whenNotPaused
        nonReentrant
    {
        s_amountStaked[msg.sender] += msg.value;
        s_contractBalance += msg.value;
        s_validStaker[msg.sender] = true;
        s_addressToId[msg.sender] = s_stakerCounter;
        s_idToAddress[s_stakerCounter] = msg.sender;
        s_stakerCounter++;

        emit AssetsStaked(msg.sender, msg.value);
    }

    function redeemAssets(uint256 _amount)
        public
        mustBeAValidStaker(msg.sender)
        checkValidRedeemAmount(_amount)
        whenNotPaused
        nonReentrant
    {
        s_amountStaked[msg.sender] -= _amount;
        s_contractBalance -= _amount;
        _transfer(_amount, msg.sender);

        emit AssetsRedeemed(msg.sender, _amount);
    }

    function submitPrice(uint256 _price) external mustBeAValidStaker(msg.sender) notBlacklisted(msg.sender) {
        Round storage r = s_rounds[s_currentRoundId];

        require(block.timestamp < r.endTime, PriceOracle__RoundNotActive());
        require(!s_hasSubmitted[s_currentRoundId][msg.sender], PriceOracle__PriceAlreadySubmitted());

        r.submissions.push(Submissions({staker: msg.sender, price: _price}));

        s_hasSubmitted[s_currentRoundId][msg.sender] = true;

        emit PriceSubmitted(msg.sender, _price);
    }

    function finalizeRound() external {
        Round storage r = s_rounds[s_currentRoundId];

        require(block.timestamp >= r.endTime, PriceOracle__RoundsStillActive());
        require(!r.finalized, "Already Finalized");
        require(r.submissions.length >= 3, "Not Enough Submissions");

        uint256[] memory prices = new uint256[](r.submissions.length);

        for (uint256 i = 0; i < r.submissions.length; i++) {
            prices[i] = r.submissions[i].price;
        }

        uint256 median = _getMedian(prices);
        r.median = median;
        r.finalized = true;

        s_tataSteelStockPrice = median;

        _processRewardsAndSlashing(r);
    }

    function getStakedAssets(address _staker) public view returns (uint256) {
        return s_amountStaked[_staker];
    }

    function getContractValue() public view returns (uint256) {
        return s_contractBalance;
    }

    function getStockPrice() public view returns (uint256) {
        return s_tataSteelStockPrice;
    }

    function getStakerAddressById(uint256 _id) public view returns (address) {
        return s_idToAddress[_id];
    }

    function getIdByStakerAddress(address _staker) public view returns (uint256) {
        return s_addressToId[_staker];
    }

    function getBlacklisted(address _staker) public view returns (bool) {
        return s_blacklistedStaker[_staker];
    }
}
