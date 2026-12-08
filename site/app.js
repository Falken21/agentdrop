// AgentDrop front-end. Plain ethers v6 (CDN) — no build step.
// Reads are done through a public BSC RPC. Writes (claim / create) are signed by the
// visitor's OWN injected wallet (e.g. Binance Wallet / MetaMask in-app browser).
// No QR login, no server-side sessions, no keys ever touch this page's backend (there is none).
(function () {
  const cfg = window.AGENTDROP_CONFIG;

  const AGENTDROP_ABI = [
    "function campaignCount() view returns (uint256)",
    "function getCampaign(uint256) view returns (tuple(address creator, address token, uint256 perClaim, uint256 remaining, uint256 claimCount, uint64 endTime, bool closed))",
    "function hasClaimed(uint256, address) view returns (bool)",
    "function canClaim(uint256, address) view returns (bool)",
    "function createCampaign(address token, uint256 totalAmount, uint256 perClaim, uint64 endTime) returns (uint256)",
    "function claim(uint256 campaignId)",
    "event CampaignCreated(uint256 indexed campaignId, address indexed creator, address indexed token, uint256 totalAmount, uint256 perClaim, uint64 endTime)",
    "event Claimed(uint256 indexed campaignId, address indexed claimer, uint256 amount)",
  ];
  const ERC20_ABI = [
    "function symbol() view returns (string)",
    "function decimals() view returns (uint8)",
    "function balanceOf(address) view returns (uint256)",
    "function allowance(address, address) view returns (uint256)",
    "function approve(address, uint256) returns (bool)",
  ];
  const AGENTID_ABI = ["function balanceOf(address) view returns (uint256)"];

  const deployed = cfg.CONTRACT_ADDRESS !== "0x0000000000000000000000000000000000000000";
  let provider = null; // ethers.BrowserProvider when wallet connected
  let signer = null;
  let account = null;

  function readProvider() {
    return new ethers.JsonRpcProvider(cfg.READ_RPC);
  }
  function readContract() {
    return new ethers.Contract(cfg.CONTRACT_ADDRESS, AGENTDROP_ABI, readProvider());
  }

  async function tokenMeta(address) {
    const t = new ethers.Contract(address, ERC20_ABI, readProvider());
    let symbol = "TOKEN", decimals = 18;
    try { symbol = await t.symbol(); } catch (e) { /* keep default */ }
    try { decimals = await t.decimals(); } catch (e) { /* keep default */ }
    return { symbol, decimals };
  }

  function fmt(amount, decimals) {
    const s = ethers.formatUnits(amount, decimals);
    const [i, f] = s.split(".");
    return f && f.replace(/0+$/, "") ? i + "." + f.replace(/0+$/, "") : i;
  }

  function campaignState(c) {
    const now = Math.floor(Date.now() / 1000);
    if (c.closed) return ["closed", "Closed"];
    if (now > Number(c.endTime)) return ["ended", "Ended"];
    if (c.remaining < c.perClaim) return ["depleted", "Depleted"];
    return ["open", "Open"];
  }

  async function holdsAgentID(address) {
    const id = new ethers.Contract(cfg.AGENT_ID_ADDRESS, AGENTID_ABI, readProvider());
    try { return (await id.balanceOf(address)) > 0n; } catch (e) { return false; }
  }

  // ---------- wallet ----------
  async function connectWallet() {
    if (!window.ethereum) throw new Error("No injected wallet found. Open this page in your wallet's browser (e.g. Binance Wallet or MetaMask) to claim or create a campaign.");
    provider = new ethers.BrowserProvider(window.ethereum);
    const net = await provider.getNetwork();
    if (Number(net.chainId) !== cfg.CHAIN_ID) {
      await window.ethereum.request({
        method: "wallet_switchEthereumChain",
        params: [{ chainId: "0x" + cfg.CHAIN_ID.toString(16) }],
      });
      provider = new ethers.BrowserProvider(window.ethereum);
    }
    signer = await provider.getSigner();
    account = await signer.getAddress();
    return account;
  }

  function wireConnectButtons() {
    document.querySelectorAll("[data-connect]").forEach((btn) => {
      btn.addEventListener("click", async () => {
        const out = document.querySelector("[data-wallet-msg]");
        try {
          const a = await connectWallet();
          const has = await holdsAgentID(a);
          if (out) {
            out.className = "msg " + (has ? "ok" : "err");
            out.textContent = "Connected: " + a + (has ? " — Agent ID detected ✓" : " — this address does NOT hold an Agent ID, so it cannot claim.");
          }
          btn.textContent = a.slice(0, 6) + "…" + a.slice(-4);
          document.dispatchEvent(new CustomEvent("wallet-connected"));
        } catch (e) {
          if (out) { out.className = "msg err"; out.textContent = e.message; }
        }
      });
    });
  }

  // ---------- index page ----------
  async function loadCampaigns() {
    const list = document.getElementById("campaigns");
    const stats = document.getElementById("stats");
    if (!list) return;
    if (!deployed) {
      document.getElementById("not-deployed").style.display = "block";
      list.innerHTML = "";
      if (stats) stats.innerHTML = "";
      return;
    }
    const drop = readContract();
    const count = Number(await drop.campaignCount());
    let totalClaims = 0n;
    let html = "";
    for (let i = count - 1; i >= 0; i--) {
      const c = await drop.getCampaign(i);
      const meta = await tokenMeta(c.token);
      totalClaims += c.claimCount;
      const [cls, label] = campaignState(c);
      const ends = new Date(Number(c.endTime) * 1000).toLocaleString();
      html +=
        '<div class="campaign"><h3>Campaign #' + i + ' — ' + meta.symbol + '</h3>' +
        '<div class="meta">Per claim: <b>' + fmt(c.perClaim, meta.decimals) + " " + meta.symbol + "</b> · " +
        "Remaining: " + fmt(c.remaining, meta.decimals) + " · Claims so far: " + c.claimCount.toString() + "</div>" +
        '<div class="meta">Token: <a href="' + cfg.EXPLORER + "/token/" + c.token + '" target="_blank" rel="noopener">' + c.token + "</a></div>" +
        '<div class="meta">Ends: ' + ends + '</div>' +
        '<p><span class="badge ' + cls + '">' + label + "</span> " +
        '<button data-claim="' + i + '" ' + (cls !== "open" ? "disabled" : "") + ">Claim</button></p>" +
        '<div class="msg" data-claim-msg="' + i + '"></div></div>';
    }
    list.innerHTML = html || '<p class="meta">No campaigns yet. Be the first to create one.</p>';
    if (stats) {
      stats.innerHTML =
        '<div class="stat"><b>' + count + "</b><span>Campaigns</span></div>" +
        '<div class="stat"><b>' + totalClaims.toString() + "</b><span>Total claims (unique Agent ID holders)</span></div>" +
        '<div class="stat"><b>1</b><span>Claim per Agent ID per campaign — Sybil-proof by design</span></div>';
    }
    list.querySelectorAll("[data-claim]").forEach((btn) => {
      btn.addEventListener("click", () => doClaim(btn));
    });
  }

  async function doClaim(btn) {
    const id = btn.getAttribute("data-claim");
    const msg = document.querySelector('[data-claim-msg="' + id + '"]');
    const say = (t, ok) => { if (msg) { msg.textContent = t; msg.className = "msg " + (ok ? "ok" : "err"); } };
    try {
      if (!signer) await connectWallet();
      const drop = new ethers.Contract(cfg.CONTRACT_ADDRESS, AGENTDROP_ABI, signer);
      if (!(await holdsAgentID(account))) {
        say("Your address does not hold an Agent ID, so it cannot claim. Agent ID is what makes this drop Sybil-proof.", false);
        return;
      }
      if (!(await drop.canClaim(id, account))) {
        say("This address cannot claim here (already claimed, campaign ended, or depleted).", false);
        return;
      }
      say("Confirm the claim transaction in your wallet…", true);
      const tx = await drop.claim(id);
      say("Transaction sent: " + tx.hash + " — waiting for confirmation…", true);
      await tx.wait();
      say("Claimed! View on BscScan: " + cfg.EXPLORER + "/tx/" + tx.hash, true);
      loadCampaigns();
    } catch (e) {
      say("Claim failed: " + (e.shortMessage || e.message), false);
    }
  }

  // ---------- create page ----------
  function wireCreateForm() {
    const form = document.getElementById("create-form");
    if (!form) return;
    const msg = document.getElementById("create-msg");
    const say = (t, ok) => { if (msg) { msg.textContent = t; msg.className = "msg " + (ok ? "ok" : "err"); } };
    form.addEventListener("submit", async (ev) => {
      ev.preventDefault();
      if (!deployed) { say("The AgentDrop contract is not deployed yet.", false); return; }
      try {
        if (!signer) await connectWallet();
        const tokenAddr = document.getElementById("f-token").value.trim();
        const totalHuman = document.getElementById("f-total").value.trim();
        const perHuman = document.getElementById("f-per").value.trim();
        const days = parseFloat(document.getElementById("f-days").value.trim());
        if (!ethers.isAddress(tokenAddr)) throw new Error("Invalid token address.");
        if (!(days > 0)) throw new Error("Duration must be a positive number of days.");
        const meta = await tokenMeta(tokenAddr);
        const total = ethers.parseUnits(totalHuman, meta.decimals);
        const per = ethers.parseUnits(perHuman, meta.decimals);
        const endTime = Math.floor(Date.now() / 1000) + Math.floor(days * 86400);

        const token = new ethers.Contract(tokenAddr, ERC20_ABI, signer);
        const bal = await token.balanceOf(account);
        if (bal < total) throw new Error("Your balance of " + meta.symbol + " is lower than the campaign total.");
        const allowance = await token.allowance(account, cfg.CONTRACT_ADDRESS);
        if (allowance < total) {
          say("Step 1 of 2: confirm the token approval in your wallet…", true);
          const atx = await token.approve(cfg.CONTRACT_ADDRESS, total);
          await atx.wait();
        }
        say("Step 2 of 2: confirm campaign creation in your wallet…", true);
        const drop = new ethers.Contract(cfg.CONTRACT_ADDRESS, AGENTDROP_ABI, signer);
        const tx = await drop.createCampaign(tokenAddr, total, per, endTime);
        const rcpt = await tx.wait();
        say("Campaign created! Tx: " + cfg.EXPLORER + "/tx/" + tx.hash + " (receipt block " + rcpt.blockNumber + ")", true);
      } catch (e) {
        say("Failed: " + (e.shortMessage || e.message), false);
      }
    });
  }

  document.addEventListener("DOMContentLoaded", () => {
    wireConnectButtons();
    loadCampaigns().catch((e) => {
      const list = document.getElementById("campaigns");
      if (list) list.innerHTML = '<p class="msg err">Could not load campaigns: ' + e.message + "</p>";
    });
    wireCreateForm();
  });
})();
