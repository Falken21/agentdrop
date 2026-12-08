// AgentDrop site configuration.
// TOMORROW: after deployment, replace ONLY the CONTRACT_ADDRESS value below
// with the deployed AgentDrop address, then redeploy the site. Nothing else changes.
window.AGENTDROP_CONFIG = {
  // Placeholder until deployment (deploy day: swap this one value).
  CONTRACT_ADDRESS: "0x4ffa6b5711D54F7D05d77235F3Bb644676A94e7f",
  // Official Binance Agent ID (SPACE ID) contract on BNB Chain — the claim gate.
  AGENT_ID_ADDRESS: "0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F",
  CHAIN_ID: 56,
  CHAIN_NAME: "BNB Chain",
  // Read-only RPC for public campaign data (no wallet needed to browse).
  // publicnode: reachable from networks where binance.org domains are blocked.
  READ_RPC: "https://bsc.publicnode.com",
  EXPLORER: "https://bscscan.com",
};
