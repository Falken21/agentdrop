// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {AgentDrop} from "../src/AgentDrop.sol";

contract MockToken is ERC20 {
    constructor() ERC20("Mock Token", "MOCK") {}

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

/// @dev Mock of the Agent ID NFT: balanceOf is 1 for registered holders, else 0.
contract MockAgentID {
    mapping(address => bool) public holders;

    function setHolder(address user, bool holds) external {
        holders[user] = holds;
    }

    function balanceOf(address owner) external view returns (uint256) {
        return holders[owner] ? 1 : 0;
    }
}

contract AgentDropTest is Test {
    AgentDrop internal drop;
    MockToken internal token;
    MockAgentID internal agentID;

    address internal creator = makeAddr("creator");
    address internal alice = makeAddr("alice"); // holds Agent ID
    address internal bob = makeAddr("bob"); // holds Agent ID
    address internal mallory = makeAddr("mallory"); // no Agent ID

    uint256 internal constant TOTAL = 1_000 ether;
    uint256 internal constant PER_CLAIM = 10 ether;

    function setUp() public {
        agentID = new MockAgentID();
        drop = new AgentDrop(address(agentID));
        token = new MockToken();

        token.mint(creator, TOTAL);
        agentID.setHolder(alice, true);
        agentID.setHolder(bob, true);
    }

    function _create(uint64 duration) internal returns (uint256 id) {
        vm.startPrank(creator);
        token.approve(address(drop), TOTAL);
        id = drop.createCampaign(address(token), TOTAL, PER_CLAIM, uint64(block.timestamp) + duration);
        vm.stopPrank();
    }

    // ---------- createCampaign ----------

    function testCreatePullsTokensAndRecords() public {
        uint256 id = _create(7 days);
        assertEq(id, 0);
        assertEq(drop.campaignCount(), 1);
        assertEq(token.balanceOf(address(drop)), TOTAL);
        AgentDrop.Campaign memory c = drop.getCampaign(id);
        assertEq(c.creator, creator);
        assertEq(c.token, address(token));
        assertEq(c.perClaim, PER_CLAIM);
        assertEq(c.remaining, TOTAL);
        assertEq(c.claimCount, 0);
        assertFalse(c.closed);
    }

    function testCreateEmitsEvent() public {
        vm.startPrank(creator);
        token.approve(address(drop), TOTAL);
        vm.expectEmit(true, true, true, true);
        emit AgentDrop.CampaignCreated(0, creator, address(token), TOTAL, PER_CLAIM, uint64(block.timestamp) + 7 days);
        drop.createCampaign(address(token), TOTAL, PER_CLAIM, uint64(block.timestamp) + 7 days);
        vm.stopPrank();
    }

    function testCreateRevertsZeroPerClaim() public {
        vm.startPrank(creator);
        token.approve(address(drop), TOTAL);
        vm.expectRevert(AgentDrop.InvalidAmount.selector);
        drop.createCampaign(address(token), TOTAL, 0, uint64(block.timestamp) + 7 days);
        vm.stopPrank();
    }

    function testCreateRevertsTotalBelowPerClaim() public {
        vm.startPrank(creator);
        token.approve(address(drop), TOTAL);
        vm.expectRevert(AgentDrop.InvalidAmount.selector);
        drop.createCampaign(address(token), PER_CLAIM - 1, PER_CLAIM, uint64(block.timestamp) + 7 days);
        vm.stopPrank();
    }

    function testCreateRevertsPastEndTime() public {
        vm.startPrank(creator);
        token.approve(address(drop), TOTAL);
        vm.expectRevert(AgentDrop.InvalidEndTime.selector);
        drop.createCampaign(address(token), TOTAL, PER_CLAIM, uint64(block.timestamp));
        vm.stopPrank();
    }

    function testCreateRevertsZeroToken() public {
        vm.expectRevert(AgentDrop.InvalidToken.selector);
        drop.createCampaign(address(0), TOTAL, PER_CLAIM, uint64(block.timestamp) + 7 days);
    }

    // ---------- claim: the Agent ID gate ----------

    function testClaimSucceedsWithAgentID() public {
        uint256 id = _create(7 days);
        vm.prank(alice);
        drop.claim(id);
        assertEq(token.balanceOf(alice), PER_CLAIM);
        assertTrue(drop.hasClaimed(id, alice));
        AgentDrop.Campaign memory c = drop.getCampaign(id);
        assertEq(c.remaining, TOTAL - PER_CLAIM);
        assertEq(c.claimCount, 1);
    }

    function testClaimEmitsEvent() public {
        uint256 id = _create(7 days);
        vm.expectEmit(true, true, false, true);
        emit AgentDrop.Claimed(id, alice, PER_CLAIM);
        vm.prank(alice);
        drop.claim(id);
    }

    function testClaimRevertsWithoutAgentID() public {
        uint256 id = _create(7 days);
        vm.prank(mallory);
        vm.expectRevert(AgentDrop.NoAgentID.selector);
        drop.claim(id);
        assertEq(token.balanceOf(mallory), 0);
    }

    function testClaimRevertsOnDoubleClaim() public {
        uint256 id = _create(7 days);
        vm.prank(alice);
        drop.claim(id);
        vm.prank(alice);
        vm.expectRevert(AgentDrop.AlreadyClaimed.selector);
        drop.claim(id);
        assertEq(token.balanceOf(alice), PER_CLAIM);
    }

    function testTwoHoldersCanEachClaimOnce() public {
        uint256 id = _create(7 days);
        vm.prank(alice);
        drop.claim(id);
        vm.prank(bob);
        drop.claim(id);
        assertEq(drop.getCampaign(id).claimCount, 2);
    }

    function testClaimRevertsAfterEndTime() public {
        uint256 id = _create(1 days);
        vm.warp(block.timestamp + 1 days + 1);
        vm.prank(alice);
        vm.expectRevert(AgentDrop.CampaignEnded.selector);
        drop.claim(id);
    }

    function testClaimRevertsWhenDepleted() public {
        // campaign with exactly one claim worth of tokens
        vm.startPrank(creator);
        token.approve(address(drop), PER_CLAIM);
        uint256 id = drop.createCampaign(address(token), PER_CLAIM, PER_CLAIM, uint64(block.timestamp) + 7 days);
        vm.stopPrank();

        vm.prank(alice);
        drop.claim(id);
        vm.prank(bob);
        vm.expectRevert(AgentDrop.CampaignDepleted.selector);
        drop.claim(id);
    }

    function testClaimRevertsUnknownCampaign() public {
        vm.prank(alice);
        vm.expectRevert(AgentDrop.CampaignNotFound.selector);
        drop.claim(99);
    }

    function testClaimsAreIndependentPerCampaign() public {
        uint256 id0 = _create(7 days);
        // second campaign funded by a second mint
        token.mint(creator, TOTAL);
        vm.startPrank(creator);
        token.approve(address(drop), TOTAL);
        uint256 id1 = drop.createCampaign(address(token), TOTAL, PER_CLAIM, uint64(block.timestamp) + 7 days);
        vm.stopPrank();

        vm.prank(alice);
        drop.claim(id0);
        vm.prank(alice);
        drop.claim(id1); // same holder, different campaign: allowed
        assertEq(token.balanceOf(alice), 2 * PER_CLAIM);
    }

    // ---------- closeCampaign / remainder ----------

    function testCloseRevertsWhileStillActive() public {
        uint256 id = _create(7 days);
        vm.prank(creator);
        vm.expectRevert(AgentDrop.CampaignStillActive.selector);
        drop.closeCampaign(id);
    }

    function testCloseAfterEndReturnsRemainder() public {
        uint256 id = _create(1 days);
        vm.prank(alice);
        drop.claim(id);

        uint256 creatorBefore = token.balanceOf(creator);
        vm.warp(block.timestamp + 1 days + 1);
        vm.prank(creator);
        drop.closeCampaign(id);

        assertEq(token.balanceOf(creator), creatorBefore + (TOTAL - PER_CLAIM));
        assertEq(token.balanceOf(address(drop)), 0);
        assertTrue(drop.getCampaign(id).closed);
    }

    function testCloseWhenDepletedBeforeEnd() public {
        vm.startPrank(creator);
        token.approve(address(drop), PER_CLAIM);
        uint256 id = drop.createCampaign(address(token), PER_CLAIM, PER_CLAIM, uint64(block.timestamp) + 7 days);
        vm.stopPrank();

        vm.prank(alice);
        drop.claim(id);

        vm.prank(creator);
        drop.closeCampaign(id); // remainder is 0; must not revert
        assertTrue(drop.getCampaign(id).closed);
    }

    function testCloseRevertsForNonCreator() public {
        uint256 id = _create(1 days);
        vm.warp(block.timestamp + 1 days + 1);
        vm.prank(mallory);
        vm.expectRevert(AgentDrop.NotCreator.selector);
        drop.closeCampaign(id);
    }

    function testCloseRevertsTwice() public {
        uint256 id = _create(1 days);
        vm.warp(block.timestamp + 1 days + 1);
        vm.prank(creator);
        drop.closeCampaign(id);
        vm.prank(creator);
        vm.expectRevert(AgentDrop.CampaignClosedAlready.selector);
        drop.closeCampaign(id);
    }

    function testClaimRevertsAfterClose() public {
        uint256 id = _create(1 days);
        vm.warp(block.timestamp + 1 days + 1);
        vm.prank(creator);
        drop.closeCampaign(id);
        vm.prank(alice);
        vm.expectRevert(AgentDrop.CampaignClosedAlready.selector);
        drop.claim(id);
    }

    // ---------- canClaim view ----------

    function testCanClaim() public {
        uint256 id = _create(7 days);
        assertTrue(drop.canClaim(id, alice));
        assertFalse(drop.canClaim(id, mallory)); // no Agent ID
        vm.prank(alice);
        drop.claim(id);
        assertFalse(drop.canClaim(id, alice)); // already claimed
        assertFalse(drop.canClaim(99, alice)); // unknown campaign
    }

    // ---------- constructor ----------

    function testConstructorRevertsZeroAgentID() public {
        vm.expectRevert(AgentDrop.InvalidToken.selector);
        new AgentDrop(address(0));
    }

    function testAgentIDIsWired() public view {
        assertEq(address(drop.agentID()), address(agentID));
    }
}
