// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {AgentDrop} from "../src/AgentDrop.sol";

/// @notice Deploys AgentDrop wired to the official Binance Agent ID contract on BNB Chain.
/// @dev TOMORROW'S DEPLOY (Falken signs with his own wallet — nothing is deployed by
///      preparing this script):
///
///      1. Falken's deploy wallet needs a small amount of BNB for gas (see STATUS file
///         for the current estimate) and must be the wallet he controls.
///      2. From the repo root:
///           forge script script/Deploy.s.sol --rpc-url https://bsc-dataseed.binance.org \
///             --broadcast --private-key <DEPLOYER_PRIVATE_KEY>
///         (or replace --private-key with --ledger / a keystore flag — the key never
///          leaves Falken's machine and is never shared with the agent.)
///      3. Note the printed AgentDrop address, then verify on BscScan:
///           forge verify-contract <ADDRESS> src/AgentDrop.sol:AgentDrop \
///             --chain bsc --constructor-args $(cast abi-encode "constructor(address)" 0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F)
///      4. Put the address into site/config.js (CONTRACT_ADDRESS) and redeploy the site.
contract Deploy is Script {
    /// Official Binance Agent ID (SPACE ID) contract on BNB Chain mainnet.
    address internal constant AGENT_ID = 0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F;

    function run() external returns (AgentDrop deployed) {
        vm.startBroadcast();
        deployed = new AgentDrop(AGENT_ID);
        vm.stopBroadcast();
        console.log("AgentDrop deployed at:", address(deployed));
        console.log("Agent ID gate:", address(deployed.agentID()));
    }
}
