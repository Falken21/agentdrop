// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @notice Minimal interface of the official Binance Agent ID NFT (SPACE ID, ERC-721,
///         non-transferable) on BNB Chain: 0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F
interface IAgentID {
    function balanceOf(address owner) external view returns (uint256);
}

/// @title AgentDrop — Agent-ID-gated, anti-Sybil claim campaigns on BNB Chain
/// @notice Anyone can fund a claim campaign with an ERC-20 token. Only addresses that
///         hold a Binance Agent ID can claim, and each address can claim at most once
///         per campaign. Agent ID is non-transferable and one-per-person, so a single
///         human cannot multiply claims with fresh wallets.
///
/// @dev OWNER RIGHTS DISCLOSURE (required transparency):
///      - This contract has NO owner and NO admin. The deployer keeps no special
///        privileges after deployment: no pause, no upgrade, no fee, no way to touch
///        funds belonging to other campaigns.
///      - The only privileged role is each campaign's own creator, who may recover
///        ONLY their own campaign's leftover tokens, and ONLY after that campaign has
///        ended (past its endTime) or is depleted (remaining < perClaim).
///      - The Agent ID contract address is fixed at deployment (immutable) and must be
///        the official Binance Agent ID contract for claims to be meaningful.
contract AgentDrop is ReentrancyGuard {
    using SafeERC20 for IERC20;

    /// @notice The official Agent ID contract checked on every claim.
    IAgentID public immutable agentID;

    /// @notice Total number of campaigns ever created (also the next campaign id).
    uint256 public campaignCount;

    struct Campaign {
        address creator;
        address token;
        uint256 perClaim; // tokens paid per claim
        uint256 remaining; // tokens still available to claim
        uint256 claimCount; // number of successful claims
        uint64 endTime; // claims close at this timestamp
        bool closed; // creator has recovered the remainder
    }

    mapping(uint256 => Campaign) public campaigns;
    mapping(uint256 => mapping(address => bool)) public hasClaimed;

    event CampaignCreated(
        uint256 indexed campaignId,
        address indexed creator,
        address indexed token,
        uint256 totalAmount,
        uint256 perClaim,
        uint64 endTime
    );
    event Claimed(uint256 indexed campaignId, address indexed claimer, uint256 amount);
    event CampaignClosed(uint256 indexed campaignId, address indexed creator, uint256 remainderReturned);

    error InvalidToken();
    error InvalidAmount();
    error InvalidEndTime();
    error CampaignNotFound();
    error CampaignClosedAlready();
    error CampaignEnded();
    error CampaignStillActive();
    error CampaignDepleted();
    error NoAgentID();
    error AlreadyClaimed();
    error NotCreator();

    constructor(address agentID_) {
        if (agentID_ == address(0)) revert InvalidToken();
        agentID = IAgentID(agentID_);
    }

    /// @notice Create a campaign and fund it. Pulls `totalAmount` of `token` from the
    ///         caller (approve this contract first). The recorded funding is the amount
    ///         actually received, so fee-on-transfer tokens cannot corrupt accounting.
    /// @return campaignId The id of the new campaign.
    function createCampaign(address token, uint256 totalAmount, uint256 perClaim, uint64 endTime)
        external
        nonReentrant
        returns (uint256 campaignId)
    {
        if (token == address(0)) revert InvalidToken();
        if (perClaim == 0 || totalAmount < perClaim) revert InvalidAmount();
        if (endTime <= block.timestamp) revert InvalidEndTime();

        campaignId = campaignCount++;

        uint256 balanceBefore = IERC20(token).balanceOf(address(this));
        IERC20(token).safeTransferFrom(msg.sender, address(this), totalAmount);
        uint256 received = IERC20(token).balanceOf(address(this)) - balanceBefore;
        if (received < perClaim) revert InvalidAmount();

        campaigns[campaignId] = Campaign({
            creator: msg.sender,
            token: token,
            perClaim: perClaim,
            remaining: received,
            claimCount: 0,
            endTime: endTime,
            closed: false
        });

        emit CampaignCreated(campaignId, msg.sender, token, received, perClaim, endTime);
    }

    /// @notice Claim from a campaign. Caller must hold an Agent ID and must not have
    ///         claimed from this campaign before.
    function claim(uint256 campaignId) external nonReentrant {
        if (campaignId >= campaignCount) revert CampaignNotFound();
        Campaign storage c = campaigns[campaignId];

        // checks
        if (c.closed) revert CampaignClosedAlready();
        if (block.timestamp > c.endTime) revert CampaignEnded();
        if (c.remaining < c.perClaim) revert CampaignDepleted();
        if (!(agentID.balanceOf(msg.sender) > 0)) revert NoAgentID();
        if (hasClaimed[campaignId][msg.sender]) revert AlreadyClaimed();

        // effects
        hasClaimed[campaignId][msg.sender] = true;
        c.remaining -= c.perClaim;
        c.claimCount += 1;

        // interaction
        IERC20(c.token).safeTransfer(msg.sender, c.perClaim);

        emit Claimed(campaignId, msg.sender, c.perClaim);
    }

    /// @notice Close a campaign and return its leftover tokens to its creator.
    ///         Only the campaign's creator, and only once the campaign has ended
    ///         (past endTime) or is depleted (remaining < perClaim).
    function closeCampaign(uint256 campaignId) external nonReentrant {
        if (campaignId >= campaignCount) revert CampaignNotFound();
        Campaign storage c = campaigns[campaignId];

        if (msg.sender != c.creator) revert NotCreator();
        if (c.closed) revert CampaignClosedAlready();
        if (block.timestamp <= c.endTime && c.remaining >= c.perClaim) revert CampaignStillActive();

        uint256 remainder = c.remaining;

        // effects before interaction
        c.closed = true;
        c.remaining = 0;

        if (remainder > 0) {
            IERC20(c.token).safeTransfer(c.creator, remainder);
        }

        emit CampaignClosed(campaignId, c.creator, remainder);
    }

    /// @notice Full campaign record (convenience getter for front-ends).
    function getCampaign(uint256 campaignId) external view returns (Campaign memory) {
        if (campaignId >= campaignCount) revert CampaignNotFound();
        return campaigns[campaignId];
    }

    /// @notice Whether `user` could successfully claim from a campaign right now.
    function canClaim(uint256 campaignId, address user) external view returns (bool) {
        if (campaignId >= campaignCount) return false;
        Campaign storage c = campaigns[campaignId];
        return !c.closed && block.timestamp <= c.endTime && c.remaining >= c.perClaim && !hasClaimed[campaignId][user]
            && agentID.balanceOf(user) > 0;
    }
}
