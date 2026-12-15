// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @title VestingVault — token vesting with cliff, linear unlock and revocation (STUDENT STARTER)
/// @notice One vault holds tokens for many beneficiaries. The owner (e.g. the project team)
///         creates schedules; beneficiaries (team, investors, advisors) receive tokens over time.
contract VestingVault is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    // ============================================================
    //  PROVIDED PART (identical to the student starter file)
    // ============================================================
    struct Schedule {
        address beneficiary;
        uint256 total;      // total tokens promised
        uint256 released;   // tokens already paid out
        uint64 start;       // unix time when vesting starts
        uint64 cliff;       // seconds after `start` before ANY token vests
        uint64 duration;    // seconds after `start` when 100% is vested
        uint64 revokedAt;   // 0 while not revoked
        bool revocable;
        bool revoked;
    }

    IERC20 public immutable token;
    uint256 public scheduleCount;                       // ids start from 1
    uint256 public totalAllocated;                      // tokens promised to beneficiaries and not yet paid out
    mapping(uint256 => Schedule) public schedules;
    mapping(address => uint256[]) private _schedulesOf;

    event ScheduleCreated(uint256 indexed id, address indexed beneficiary, uint256 amount, uint64 start, uint64 cliff, uint64 duration, bool revocable);
    event Released(uint256 indexed id, address indexed beneficiary, uint256 amount);
    event Revoked(uint256 indexed id, uint256 returnedToOwner);
    event ScheduleTransferred(uint256 indexed id, address indexed from, address indexed to);

    constructor(IERC20 token_) Ownable(msg.sender) {
        require(address(token_) != address(0), "zero token");
        token = token_;
    }

    // ============================================================
    //  YOUR CODE STARTS HERE
    // ============================================================

    /// @notice Allocate funded tokens to a beneficiary.
    /// @param beneficiary Recipient of vested tokens.
    /// @param amount Total allocation in token base units.
    /// @param start Unix start time.
    /// @param cliff Seconds from start before any vesting.
    /// @param duration Total vesting seconds from start.
    /// @param revocable Whether the owner may revoke unvested tokens.
    function createSchedule(address beneficiary, uint256 amount, uint64 start, uint64 cliff, uint64 duration, bool revocable) external onlyOwner nonReentrant returns (uint256 id) {
        require(beneficiary != address(0) && amount > 0 && duration > 0 && cliff <= duration, "invalid schedule");
        require(token.balanceOf(address(this)) >= totalAllocated + amount, "insufficient funds");
        id = ++scheduleCount;
        schedules[id] = Schedule(beneficiary, amount, 0, start, cliff, duration, 0, revocable, false);
        _schedulesOf[beneficiary].push(id);
        totalAllocated += amount;
        emit ScheduleCreated(id, beneficiary, amount, start, cliff, duration, revocable);
    }
    function _get(uint256 id) internal view returns (Schedule storage s) {
        require(id != 0 && id <= scheduleCount, "unknown schedule");
        s = schedules[id];
    }
    function _vested(Schedule storage s) internal view returns (uint256) {
        uint256 t = s.revoked ? s.revokedAt : block.timestamp;
        uint256 start = s.start;
        if (t < start + s.cliff) return 0;
        if (t >= start + s.duration) return s.total;
        return Math.mulDiv(s.total, t - start, s.duration);
    }
    /// @notice Total vested tokens, including prior payouts.
    /// @param id Schedule identifier.
    function vestedAmount(uint256 id) public view returns (uint256) { return _vested(_get(id)); }
    /// @notice Tokens currently available for payout.
    /// @param id Schedule identifier.
    function releasable(uint256 id) public view returns (uint256) {
        Schedule storage s = _get(id);
        return _vested(s) - s.released;
    }
    /// @notice Trigger payment to the beneficiary, regardless of caller.
    /// @param id Schedule identifier.
    function release(uint256 id) external nonReentrant {
        Schedule storage s = _get(id);
        uint256 amount = _vested(s) - s.released;
        require(amount > 0, "nothing to release");
        s.released += amount;
        totalAllocated -= amount;
        token.safeTransfer(s.beneficiary, amount);
        emit Released(id, s.beneficiary, amount);
    }
    /// @notice Freeze vesting and return only unvested tokens to the owner.
    /// @param id Schedule identifier.
    function revoke(uint256 id) external onlyOwner nonReentrant {
        Schedule storage s = _get(id);
        require(s.revocable && !s.revoked, "cannot revoke");
        uint256 amount = s.total - _vested(s);
        s.revoked = true;
        s.revokedAt = uint64(block.timestamp);
        totalAllocated -= amount;
        if (amount != 0) token.safeTransfer(owner(), amount);
        emit Revoked(id, amount);
    }
    /// @notice Withdraw only tokens not reserved for beneficiaries.
    /// @param to Destination address.
    function withdrawUnallocated(address to) external onlyOwner nonReentrant returns (uint256 amount) {
        require(to != address(0), "zero recipient");
        amount = token.balanceOf(address(this)) - totalAllocated;
        require(amount > 0, "nothing to withdraw");
        token.safeTransfer(to, amount);
    }
    /// @notice List schedules currently assigned to an address.
    /// @param beneficiary Recipient address.
    function schedulesOf(address beneficiary) external view returns (uint256[] memory) { return _schedulesOf[beneficiary]; }
    /// @notice Transfer a schedule while preserving its payment history.
    /// @param id Schedule identifier.
    /// @param newBeneficiary New recipient address.
    function transferSchedule(uint256 id, address newBeneficiary) external nonReentrant {
        Schedule storage s = _get(id);
        address from = s.beneficiary;
        require(msg.sender == from && newBeneficiary != address(0), "invalid transfer");
        if (from != newBeneficiary) {
            uint256[] storage ids = _schedulesOf[from];
            for (uint256 i; i < ids.length; ++i) {
                if (ids[i] == id) { ids[i] = ids[ids.length - 1]; ids.pop(); break; }
            }
            s.beneficiary = newBeneficiary;
            _schedulesOf[newBeneficiary].push(id);
        }
        emit ScheduleTransferred(id, from, newBeneficiary);
    }
}
