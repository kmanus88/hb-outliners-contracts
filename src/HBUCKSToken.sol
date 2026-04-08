// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Pausable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/// @title HBUCKS Token - ERC-20 token for HB Outliners (BASE L2)
/// @notice v2: Hardened after security audit (2026-04-07).
/// Finite supply currency: 1,000,000,000 HBUCKS max.
/// Only the game server bridge can mint/burn tokens.
contract HBUCKSToken is ERC20, ERC20Pausable, AccessControl {
    bytes32 public constant BRIDGE_ROLE = keccak256("BRIDGE_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    uint256 public constant MAX_SUPPLY = 1_000_000_000 * 10**18; // 1B tokens

    constructor(address admin) ERC20("HB Outliners HBUCKS", "HBUCKS") {
        require(admin != address(0), "HBUCKS: admin is zero");
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(BRIDGE_ROLE, admin);
        _grantRole(PAUSER_ROLE, admin);
    }

    /// @notice Mint tokens to an address (bridge: game -> chain export)
    /// @dev Only callable by BRIDGE_ROLE. Enforces MAX_SUPPLY cap.
    function mint(address to, uint256 amount) external onlyRole(BRIDGE_ROLE) {
        require(to != address(0), "HBUCKS: mint to zero");
        require(totalSupply() + amount <= MAX_SUPPLY, "HBUCKS: exceeds max supply");
        _mint(to, amount);
    }

    /// @notice Burn tokens from caller (bridge: chain -> game import)
    function burn(uint256 amount) external {
        _burn(msg.sender, amount);
    }

    /// @notice Burn tokens from an address (requires allowance)
    function burnFrom(address account, uint256 amount) external {
        _spendAllowance(account, msg.sender, amount);
        _burn(account, amount);
    }

    /// @notice Pause all transfers (emergency stop). PAUSER_ROLE only.
    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }

    /// @notice Resume transfers. PAUSER_ROLE only.
    function unpause() external onlyRole(PAUSER_ROLE) {
        _unpause();
    }

    // ---- Required overrides ----

    function _update(address from, address to, uint256 value)
        internal
        override(ERC20, ERC20Pausable)
    {
        super._update(from, to, value);
    }
}
