//SPDX-Licesne-Identifier: MIT
pragma solidity ^0.8.18;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {PriceOracle} from "./PriceOracle.sol";

contract TokenizedTataSteelStock is ERC20, Pausable, Ownable {
    PriceOracle priceOracle;

    error TokenizedTataSteelStock__NotEngine();

    modifier onlyEngine() {
        require(msg.sender == address(priceOracle), TokenizedTataSteelStock__NotEngine());
        _;
    }

    constructor() ERC20("TATA STEEL", "sTATASTEEL") Ownable(msg.sender) {}

    function mint(address _minter, uint256 _amount) external whenNotPaused onlyEngine {
        _mint(_minter, _amount);
    }

    function burn(address _burner, uint256 _amount) external whenNotPaused onlyEngine {
        _burn(_burner, _amount);
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    function _update(address from, address to, uint256 amount) internal override(ERC20) whenNotPaused {
        super._update(from, to, amount);
    }

    function getStockAddress() public view returns (address) {
        return address(this);
    }

    function setEngineAddress(address _engine) external onlyOwner {
        priceOracle = PriceOracle(_engine);
    }
}
