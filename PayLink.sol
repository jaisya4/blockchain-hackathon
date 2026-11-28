// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title PayLink
/// @notice Stablecoin payment requests with escrow. A payee creates a request, a payer funds it,
///         and the payer releases the money once satisfied. If the payer never releases, the
///         payer can reclaim funds after the deadline; the payee can also refund at any time.
/// @dev Prototype for a hackathon. Not audited.
contract PayLink is ReentrancyGuard, Ownable {
    using SafeERC20 for IERC20;

    enum Status { Open, Funded, Released, Refunded, Cancelled }

    struct Request {
        address payee;
        address payer;          // zero until funded
        address allowedPayer;   // zero = anyone may pay
        IERC20 token;
        uint256 amount;
        uint64 deadline;        // payer may reclaim after this time if still Funded
        Status status;
        string memo;
    }

    uint16 public constant MAX_FEE_BPS = 100; // 1%
    uint16 public feeBps = 50;                // 0.5% taken from payee on release
    address public feeRecipient;

    uint256 public nextId;
    mapping(uint256 => Request) private _requests;

    event Created(uint256 indexed id, address indexed payee, address indexed token, uint256 amount, uint64 deadline, string memo);
    event Funded(uint256 indexed id, address indexed payer);
    event Released(uint256 indexed id, uint256 paidToPayee, uint256 fee);
    event Refunded(uint256 indexed id, address indexed by);
    event Cancelled(uint256 indexed id);
    event FeeUpdated(uint16 feeBps, address feeRecipient);

    constructor(address _feeRecipient) Ownable(msg.sender) {
        feeRecipient = _feeRecipient;
    }

    function create(
        address token,
        uint256 amount,
        uint64 deadline,
        string calldata memo,
        address allowedPayer
    ) external returns (uint256 id) {
        require(token != address(0), "token required");
        require(amount > 0, "amount is zero");
        require(deadline > block.timestamp, "deadline in past");
        require(bytes(memo).length <= 140, "memo too long");

        id = nextId++;
        _requests[id] = Request(msg.sender, address(0), allowedPayer, IERC20(token), amount, deadline, Status.Open, memo);
        emit Created(id, msg.sender, token, amount, deadline, memo);
    }

    function fund(uint256 id) external nonReentrant {
        Request storage r = _requests[id];
        require(r.status == Status.Open, "not open");
        require(block.timestamp <= r.deadline, "expired");
        require(r.allowedPayer == address(0) || r.allowedPayer == msg.sender, "payer not allowed");
        require(msg.sender != r.payee, "payee cannot pay self");

        r.payer = msg.sender;
        r.status = Status.Funded;
        r.token.safeTransferFrom(msg.sender, address(this), r.amount);
        emit Funded(id, msg.sender);
    }

    /// @notice Payer confirms the goods/work and releases funds to the payee.
    function release(uint256 id) external nonReentrant {
        Request storage r = _requests[id];
        require(r.status == Status.Funded, "not funded");
        require(msg.sender == r.payer, "only payer");

        r.status = Status.Released;
        uint256 fee = (r.amount * feeBps) / 10_000;
        uint256 payout = r.amount - fee;
        if (fee > 0) r.token.safeTransfer(feeRecipient, fee);
        r.token.safeTransfer(r.payee, payout);
        emit Released(id, payout, fee);
    }

    /// @notice Payee can refund anytime; payer can reclaim after the deadline.
    function refund(uint256 id) external nonReentrant {
        Request storage r = _requests[id];
        require(r.status == Status.Funded, "not funded");
        require(msg.sender == r.payee || (msg.sender == r.payer && block.timestamp > r.deadline), "not allowed yet");

        r.status = Status.Refunded;
        r.token.safeTransfer(r.payer, r.amount);
        emit Refunded(id, msg.sender);
    }

    function cancel(uint256 id) external {
        Request storage r = _requests[id];
        require(r.status == Status.Open, "not open");
        require(msg.sender == r.payee, "only payee");
        r.status = Status.Cancelled;
        emit Cancelled(id);
    }

    function setFee(uint16 _feeBps, address _feeRecipient) external onlyOwner {
        require(_feeBps <= MAX_FEE_BPS, "fee too high");
        require(_feeRecipient != address(0), "recipient required");
        feeBps = _feeBps;
        feeRecipient = _feeRecipient;
        emit FeeUpdated(_feeBps, _feeRecipient);
    }

    function getRequest(uint256 id) external view returns (Request memory) {
        require(id < nextId, "unknown request");
        return _requests[id];
    }
}
