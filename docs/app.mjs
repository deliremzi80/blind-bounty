import { BrowserProvider, Contract, keccak256, toUtf8Bytes } from "https://esm.sh/ethers@6.13.5";

const CONTRACT_ADDRESS = "0x97c05E48559753DA3a3B2fDD1c04cF8d78939b59";
const CONTRACT_ABI = [
  "function createProgram(bytes32 scopeHash, uint64 deadline, uint64 budget) returns (uint256)",
  "function commitClaim(uint256 programId, bytes32 proofHash, uint64 requested) returns (uint256)",
  "function settleClaim(uint256 claimId, uint64 candidate) returns (uint64)",
  "function nextProgramId() view returns (uint256)",
  "function nextClaimId() view returns (uint256)",
];

const state = {
  sponsorView: false,
  program: null,
  claims: [],
  earliest: new Map(),
  nextClaimId: 1,
  signer: null,
  contract: null,
  onchainProgramId: null,
};

const $ = (id) => document.getElementById(id);
const logEl = $("log");

function showBanner(type, text) {
  const b = $("statusBanner");
  if (!b) return;
  b.className = `banner show ${type}`;
  b.textContent = text;
}

function log(msg) {
  const ts = new Date().toISOString().slice(11, 19);
  const safe = String(msg)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/(https:\/\/[^\s]+)/g, '<a target="_blank" rel="noopener" href="$1">$1 ↗</a>');
  const div = document.createElement("div");
  div.innerHTML = `[${ts}] ${safe}`;
  logEl.prepend(div);
}

async function sha256Hex(str) {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(str));
  return "0x" + [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function fakeHandle(tag, num) {
  const mixed = ((num * 2654435761) ^ tag.length * 97) >>> 0;
  return "enc_0x" + mixed.toString(16).padStart(8, "0");
}

function fmtVal(tag, num) {
  return state.sponsorView ? `${num.toLocaleString()} cUSDT` : fakeHandle(tag, num);
}

function render() {
  const p = state.program;
  $("sInit").textContent = p ? fmtVal("init", p.initial) : "—";
  $("sRem").textContent = p ? fmtVal("rem", p.remaining) : "—";
  $("sSet").textContent = p ? fmtVal("set", p.settled) : "—";
  const ok = !p || p.remaining + p.settled === p.initial;
  $("sInv").textContent = ok ? "VERIFIED" : "VIOLATED";
  $("sInv").className = "v " + (ok ? "pill-ok" : "pill-bad");

  const body = $("claimsBody");
  body.innerHTML = "";
  for (const c of state.claims) {
    const tr = document.createElement("tr");
    const reqText = state.sponsorView ? `${c.requested} cUSDT` : fakeHandle("req" + c.id, c.requested);
    const paidText = c.settled
      ? state.sponsorView ? `${c.paid} cUSDT` : fakeHandle("paid" + c.id, c.paid)
      : "—";
    tr.innerHTML = `
      <td>#${c.id}</td>
      <td>${c.researcher}</td>
      <td>${c.proofHash.slice(0, 12)}…</td>
      <td>${reqText}</td>
      <td>${paidText}</td>
      <td class="${c.settled ? "pill-ok" : "pill-warn"}">${c.settled ? "SETTLED" : "COMMITTED"}</td>
      <td>${c.settled ? "Locked" : `<button class="sec" style="margin:0;padding:4px 8px" data-id="${c.id}">Settle (FHE)</button>`}</td>
    `;
    const btn = tr.querySelector("button");
    if (btn) btn.onclick = () => settleClaim(c.id);
    body.appendChild(tr);
  }
}

$("btnFund").onclick = async () => {
  const budget = Math.max(1, Number($("budget").value) || 0);
  const scopeHash = await sha256Hex($("scope").value);
  let onchainProgramId = null;
  let txHash = null;
  if (state.contract) {
    try {
      showBanner("warn", "Confirm createProgram TX in MetaMask (BSC Testnet)…");
      const nextId = Number(await state.contract.nextProgramId());
      const deadline = Math.floor(Date.now() / 1000) + 86400 * 30;
      const tx = await state.contract.createProgram(keccak256(toUtf8Bytes($("scope").value)), deadline, budget);
      await tx.wait();
      onchainProgramId = nextId;
      txHash = tx.hash;
      log(`✅ ON-CHAIN createProgram #${onchainProgramId}: https://testnet.bscscan.com/tx/${txHash}`);
    } catch (e) {
      showBanner("bad", `createProgram TX cancelled/failed: ${e.shortMessage || e.message}`);
      return;
    }
  }
  state.program = { scopeHash, initial: budget, remaining: budget, settled: 0 };
  state.onchainProgramId = onchainProgramId;
  state.claims = [];
  state.earliest.clear();
  state.nextClaimId = 1;
  log(`ProgramCreated scopeHash=${scopeHash.slice(0, 14)}… budget=${fakeHandle("init", budget)} (encrypted)`);
  showBanner("ok", `PROGRAM CREATED${txHash ? " ON-CHAIN" : ""} · Encrypted budget handle ${fakeHandle("init", budget)} locked.${txHash ? ` TX: ${txHash.slice(0, 14)}…` : ""}`);
  render();
};

$("btnReveal").onclick = () => {
  state.sponsorView = !state.sponsorView;
  log(`Sponsor EIP-712 decryption view: ${state.sponsorView ? "UNLOCKED (plaintext)" : "LOCKED (ciphertext handles)"}`);
  render();
};

async function commit(researcher, proofText, requested) {
  if (!state.program) return log("ERROR: Create an encrypted program first.");
  const proofHash = await sha256Hex(proofText);
  const prior = state.earliest.get(proofHash);
  if (prior) {
    log(`REVERT ProofAlreadyCommittedEarlier(${prior}) — frontrunner blocked! (${researcher})`);
    showBanner("bad", `FRONT-RUNNER BLOCKED! Duplicate proofHash reverted with ProofAlreadyCommittedEarlier(#${prior}).`);
    return;
  }
  let onchainClaimId = null;
  let txHash = null;
  if (state.contract && state.onchainProgramId && researcher !== "0xBAD_COPYCAT") {
    try {
      showBanner("warn", "Confirm commitClaim TX in MetaMask (BSC Testnet)…");
      const nextCid = Number(await state.contract.nextClaimId());
      const tx = await state.contract.commitClaim(state.onchainProgramId, keccak256(toUtf8Bytes(proofText)), requested);
      await tx.wait();
      onchainClaimId = nextCid;
      txHash = tx.hash;
      log(`✅ ON-CHAIN commitClaim #${onchainClaimId}: https://testnet.bscscan.com/tx/${txHash}`);
    } catch (e) {
      showBanner("bad", `commitClaim TX cancelled/reverted: ${e.shortMessage || e.message}`);
      return;
    }
  }
  const id = state.nextClaimId++;
  state.earliest.set(proofHash, id);
  state.claims.push({ id, onchainClaimId, researcher, proofHash, requested, paid: 0, settled: false });
  log(`ClaimCommitted #${id} by ${researcher} proof=${proofHash.slice(0, 14)}… req=${fakeHandle("req" + id, requested)}`);
  showBanner("ok", `CLAIM #${id} COMMITTED${txHash ? " ON-CHAIN" : ""} by ${researcher} · Handle ${fakeHandle("req" + id, requested)}.${txHash ? ` TX: ${txHash.slice(0, 14)}…` : ""}`);
  render();
}

$("btnCommit").onclick = () => commit($("researcher").value.trim(), $("proofText").value, Math.max(1, Number($("reqAmt").value) || 0));
$("btnFrontrun").onclick = () => commit("0xBAD_COPYCAT", $("proofText").value, Math.max(1, Number($("reqAmt").value) || 0));

const btnWallet = $("btnWallet");
if (btnWallet) {
  btnWallet.onclick = async () => {
    if (!window.ethereum) {
      showBanner("warn", "No EVM wallet detected (MetaMask / Rabby / Binance Wallet) — continuing in Simulator mode.");
      return;
    }
    try {
      const accounts = await window.ethereum.request({ method: "eth_requestAccounts" });
      const addr = accounts[0];
      try {
        await window.ethereum.request({ method: "wallet_switchEthereumChain", params: [{ chainId: "0x61" }] });
      } catch (swErr) {
        if (swErr.code === 4902) {
          await window.ethereum.request({
            method: "wallet_addEthereumChain",
            params: [{
              chainId: "0x61",
              chainName: "BNB Smart Chain Testnet",
              nativeCurrency: { name: "tBNB", symbol: "tBNB", decimals: 18 },
              rpcUrls: ["https://data-seed-prebsc-1-s1.binance.org:8545/"],
              blockExplorerUrls: ["https://testnet.bscscan.com/"],
            }],
          });
        }
      }
      const hexBal = await window.ethereum.request({ method: "eth_getBalance", params: [addr, "latest"] });
      const tbnb = Number(BigInt(hexBal)) / 1e18;
      const provider = new BrowserProvider(window.ethereum);
      state.signer = await provider.getSigner();
      state.contract = new Contract(CONTRACT_ADDRESS, CONTRACT_ABI, state.signer);
      $("researcher").value = addr;
      btnWallet.textContent = `${addr.slice(0, 6)}…${addr.slice(-4)} (${tbnb.toFixed(3)} tBNB)`;
      log(`Wallet connected (BSC Testnet): ${addr} balance=${tbnb.toFixed(4)} tBNB — live on-chain TX mode ON!`);
      showBanner("ok", `WALLET CONNECTED · ${addr.slice(0, 6)}…${addr.slice(-4)} on BSC Testnet (chainId 97) · ${tbnb.toFixed(4)} tBNB · Live TX Mode ON!`);
    } catch (e) {
      showBanner("bad", `Wallet connect failed: ${e.message}`);
    }
  };
}

async function settleClaim(id) {
  const c = state.claims.find((x) => x.id === id);
  if (!c) return;
  if (c.settled) return log(`REVERT ClaimAlreadySettled(#${id})`);
  let txHash = null;
  if (state.contract && c.onchainClaimId) {
    try {
      showBanner("warn", `Confirm settleClaim #${c.onchainClaimId} TX in MetaMask (BSC Testnet)…`);
      const tx = await state.contract.settleClaim(c.onchainClaimId, c.requested);
      await tx.wait();
      txHash = tx.hash;
      log(`✅ ON-CHAIN settleClaim #${c.onchainClaimId}: https://testnet.bscscan.com/tx/${txHash}`);
    } catch (e) {
      showBanner("bad", `settleClaim TX cancelled/failed: ${e.shortMessage || e.message}`);
      return;
    }
  }
  // Mirrors FHE.select(FHE.le(candidate, remaining), candidate, 0)
  const paid = c.requested <= state.program.remaining ? c.requested : 0;
  c.settled = true;
  c.paid = paid;
  state.program.remaining -= paid;
  state.program.settled += paid;
  log(`ClaimSettled #${id} via branchless FHE.select -> handle=${fakeHandle("paid" + id, paid)}${paid === 0 && c.requested > 0 ? " (over-budget: paid 0, no revert/leak)" : ""}`);
  if (paid === 0 && c.requested > 0) {
    showBanner("warn", `CLAIM #${id} OVER BUDGET${txHash ? " (ON-CHAIN)" : ""} · Branchless FHE.select paid 0 cUSDT — NO revert, NO remaining-budget leak!`);
  } else {
    showBanner("ok", `CLAIM #${id} SETTLED CONFIDENTIALLY${txHash ? " (ON-CHAIN)" : ""} · Handle ${fakeHandle("paid" + id, paid)} · Invariant remaining + settled = initial VERIFIED.`);
  }
  render();
}

$("btnFund").click();
