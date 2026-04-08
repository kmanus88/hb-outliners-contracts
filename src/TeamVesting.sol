// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/// @title Team Vesting - Linear vesting for HBUCKS team allocation
/// @notice 10% unlock at deploy, remaining 90% vests linearly over 6 months.
/// Also receives 30% of in-game spending from the bridge.
contract TeamVesting is Ownable {
    using SafeERC20 for IERC20;

    IERC20 public immutable token;
    address public beneficiary;

    // Vesting schedule
    uint256 public immutable vestingStart;
    uint256 public immutable vestingDuration; // 6 months in seconds
    uint256 public immutable initialUnlockBps; // 1000 = 10%
    uint256 public totalVested;  // Total tokens deposited for vesting
    uint256 public claimed;      // Total tokens already claimed

    // Spending share tracking
    uint256 public totalSpendingReceived; // Accumulated from game spending

    event TokensClaimed(address indexed beneficiary, uint256 amount);
    event SpendingShareReceived(uint256 amount);
    event BeneficiaryUpdated(address indexed oldBeneficiary, address indexed newBeneficiary);

    constructor(
        address _token,
        address _beneficiary,
        uint256 _vestingDurationSeconds // 15552000 = 6 months (180 days)
    ) Ownable(msg.sender) {
        require(_token != address(0), "Invalid token");
        require(_beneficiary != address(0), "Invalid beneficiary");

        token = IERC20(_token);
        beneficiary = _beneficiary;
        vestingStart = block.timestamp;
        vestingDuration = _vestingDurationSeconds;
        initialUnlockBps = 1000; // 10% = 1000 basis points
    }

    /// @notice Deposit tokens for vesting (called once after deploy)
    function depositVesting(uint256 amount) external onlyOwner {
        token.safeTransferFrom(msg.sender, address(this), amount);
        totalVested += amount;
    }

    /// @notice Receive spending share from game bridge (30% of in-game spending)
    /// @dev Can be called by anyone holding tokens (bridge server)
    function receiveSpendingShare(uint256 amount) external {
        token.safeTransferFrom(msg.sender, address(this), amount);
        totalSpendingReceived += amount;
        emit SpendingShareReceived(amount);
    }

    /// @notice Calculate total unlocked amount (vesting + spending share)
    function unlockedAmount() public view returns (uint256) {
        if (totalVested == 0) return totalSpendingReceived;

        // Initial unlock: 10% immediately
        uint256 initialUnlock = (totalVested * initialUnlockBps) / 10000;

        // Linear vesting of remaining 90%
        uint256 vestingPortion = totalVested - initialUnlock;
        uint256 elapsed = block.timestamp - vestingStart;

        uint256 vestedFromSchedule;
        if (elapsed >= vestingDuration) {
            vestedFromSchedule = vestingPortion; // Fully vested
        } else {
            vestedFromSchedule = (vestingPortion * elapsed) / vestingDuration;
        }

        // Total available = initial unlock + vested portion + all spending share
        return initialUnlock + vestedFromSchedule + totalSpendingReceived;
    }

    /// @notice Claim unlocked tokens
    function claim() external {
        require(msg.sender == beneficiary, "Not beneficiary");

        uint256 available = unlockedAmount();
        uint256 claimableAmt = available - claimed;
        require(claimableAmt > 0, "Nothing to claim");

        claimed += claimableAmt;
        token.safeTransfer(beneficiary, claimableAmt);

        emit TokensClaimed(beneficiary, claimableAmt);
    }

    /// @notice Update beneficiary address
    /// @dev MED-16 (2026-04-08): this IS the emergency-recovery mechanism if the
    /// beneficiary wallet is lost. The owner rotates beneficiary -> new wallet,
    /// and the new wallet can claim() everything that was already vested + any
    /// future schedule. There is NO emergency withdraw-all because that would
    /// allow the owner to bypass the vesting schedule and dump 100M HBUCKS at
    /// will, defeating the whole point. The only thing the owner CANNOT do is
    /// accelerate vesting — only time can.
    ///
    /// IMPORTANT: in a future redeploy, consider:
    ///   1. transferring ownership to a multisig (Gnosis Safe) so the owner
    ///      key is not a single point of failure
    ///   2. an "abandoned beneficiary" recovery: if the beneficiary has not
    ///      claimed for N years, anyone can trigger a forced rotation to a
    ///      DAO-controlled address
    function setBeneficiary(address newBeneficiary) external onlyOwner {
        require(newBeneficiary != address(0), "Invalid address");
        emit BeneficiaryUpdated(beneficiary, newBeneficiary);
        beneficiary = newBeneficiary;
    }

    /// @notice View claimable amount
    function claimable() external view returns (uint256) {
        return unlockedAmount() - claimed;
    }
}
