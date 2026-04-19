pragma solidity 0.7.0;

import "./IERC20.sol";
import "./IMintableToken.sol";
import "./IDividends.sol";
import "./SafeMath.sol";

contract Token is IERC20, IMintableToken, IDividends {
    // ------------------------------------------ //
    // ----- BEGIN: DO NOT EDIT THIS SECTION ---- //
    // ------------------------------------------ //
    using SafeMath for uint256;
    uint256 public totalSupply;
    uint256 public decimals = 18;
    string public name = "Test token";
    string public symbol = "TEST";
    mapping(address => uint256) public balanceOf;
    // ------------------------------------------ //
    // ----- END: DO NOT EDIT THIS SECTION ------ //
    // ------------------------------------------ //

    address[] private holders;
    mapping(address => uint256) private holderIndex;

    mapping(address => mapping(address => uint256)) private _allowance;
    mapping(address => uint256) private withdrawableDividend;

    constructor() {
        holders.push(address(0)); // index 0 = "not a holder" sentinel
    }

    // -------------------------------------------------------
    // Internal: holder list management
    // -------------------------------------------------------

    function _addHolder(address addr) private {
        if (addr == address(0)) return;
        if (holderIndex[addr] == 0) {
            holders.push(addr);
            holderIndex[addr] = holders.length - 1;
        }
    }

    function _removeHolder(address addr) private {
        uint256 idx = holderIndex[addr];
        if (idx == 0) return;

        uint256 lastIdx = holders.length - 1;
        if (idx != lastIdx) {
            address last = holders[lastIdx];
            holders[idx] = last;
            holderIndex[last] = idx;
        }
        holders.pop();
        holderIndex[addr] = 0;
    }

    // IERC20

    function allowance(
        address owner,
        address spender
    ) external view override returns (uint256) {
        return _allowance[owner][spender];
    }

    function transfer(
        address to,
        uint256 value
    ) external override returns (bool) {
        require(balanceOf[msg.sender] >= value, "insufficient balance");

        balanceOf[msg.sender] = balanceOf[msg.sender].sub(value);
        balanceOf[to] = balanceOf[to].add(value);

        if (value > 0) {
            if (balanceOf[msg.sender] == 0) _removeHolder(msg.sender);
            _addHolder(to);
        }

        return true;
    }

    function approve(
        address spender,
        uint256 value
    ) external override returns (bool) {
        _allowance[msg.sender][spender] = value;
        return true;
    }

    function transferFrom(
        address from,
        address to,
        uint256 value
    ) external override returns (bool) {
        require(balanceOf[from] >= value, "insufficient balance");
        require(
            _allowance[from][msg.sender] >= value,
            "insufficient allowance"
        );

        _allowance[from][msg.sender] = _allowance[from][msg.sender].sub(value);
        balanceOf[from] = balanceOf[from].sub(value);
        balanceOf[to] = balanceOf[to].add(value);

        if (value > 0) {
            if (balanceOf[from] == 0) _removeHolder(from);
            _addHolder(to);
        }

        return true;
    }

    // IMintableToken

    function mint() external payable override {
        require(msg.value > 0, "Send ETH to mint");
        balanceOf[msg.sender] = balanceOf[msg.sender].add(msg.value);
        totalSupply = totalSupply.add(msg.value);
        _addHolder(msg.sender);
    }

    function burn(address payable dest) external override {
        uint256 amount = balanceOf[msg.sender];
        require(amount > 0, "nothing to burn");

        balanceOf[msg.sender] = 0;
        totalSupply = totalSupply.sub(amount);
        _removeHolder(msg.sender);

        dest.transfer(amount);
    }

    // IDividends

    function getNumTokenHolders() external view override returns (uint256) {
        return holders.length - 1;
    }

    function getTokenHolder(
        uint256 index
    ) external view override returns (address) {
        require(index >= 1 && index < holders.length, "out of range");
        return holders[index];
    }

    function recordDividend() external payable override {
        require(msg.value > 0, "must send ETH");
        require(totalSupply > 0, "no token supply");

        uint256 n = holders.length;
        for (uint256 i = 1; i < n; i++) {
            address holder = holders[i];
            uint256 share = msg.value.mul(balanceOf[holder]).div(totalSupply);
            withdrawableDividend[holder] = withdrawableDividend[holder].add(
                share
            );
        }
    }

    function getWithdrawableDividend(
        address payee
    ) external view override returns (uint256) {
        return withdrawableDividend[payee];
    }

    function withdrawDividend(address payable dest) external override {
        uint256 amount = withdrawableDividend[msg.sender];
        require(amount > 0, "nothing to withdraw");

        withdrawableDividend[msg.sender] = 0;
        dest.transfer(amount);
    }
}
