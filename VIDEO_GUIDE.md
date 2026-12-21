# BlindBounty — Altyazılı Demo Video Çekme Rehberi (2:00 dk)

Seslendirme gerekmez! Ekran kaydı al (`Win + G` veya `Win + Shift + S` Video), her sahnede aşağıdaki tıklamaları yap ve İngilizce altyazı satırlarını ekle.

## Açık Olacak 3 Sekme
1. **https://deliremzi80.github.io/blind-bounty/**
2. **https://testnet.bscscan.com/address/0x97c05E48559753DA3a3B2fDD1c04cF8d78939b59**
3. **https://github.com/deliremzi80/blind-bounty**

---

## Sahne & Altyazı Akışı

| Süre | Ne Yapacaksın (Ekranda) | İngilizce Altyazı (Kopyala-Yapıştır) |
|---|---|---|
| `0:00–0:15` | Canlı siteyi aç; üstteki yeşil/sarı `What is BlindBounty?` bandı + tıklanabilir BSC Testnet TX şeridi görünsün. | `BlindBounty: Front-run-proof bug bounty & Lean 4 proof escrow powered by Zama FHEVM on BSC Testnet.` |
| `0:15–0:35` | **`Create Encrypted Program`** butonuna bas (`10000`). Üstte yeşil bildirim ve `enc_0x...` handle'larını göster. | `1. Sponsor funds encrypted euint64 cUSDT budget. Observers only see ciphertext handles.` |
| `0:35–0:55` | **`Commit Encrypted Claim`** (`4000`) → ardından **`Simulate Frontrunner Copy`** butonuna bas. Kırmızı `FRONT-RUNNER BLOCKED!` bandını göster. | `2. First-commit proofHash wins. When a copycat submits the same proof, the contract reverts.` |
| `0:55–1:20` | Claim `#1` üzerinde **`Settle (FHE)`** → sonra `reqAmt = 99999` yapıp yeni claim commit et & **`Settle (FHE)`** bas. Sarı `OVER BUDGET -> paid 0, NO leak` bandını göster. | `3. Branchless FHE.select(cand <= rem, cand, 0) settles without reverting or leaking budget.` |
| `1:20–1:35` | **`Toggle Sponsor View (EIP-712)`** tıkla → şifresiz sayılar + `Conservation Invariant: VERIFIED` görünsün. | `4. Authorized EIP-712 decryption reveals plaintext balances with verified conservation.` |
| `1:35–1:50` | **BscScan Testnet** sekmesine geç (`0x97c0...9b59` ve 3 başarılı TX: `createProgram`, `commitClaim`, `settleClaim`). | `Live on BSC Testnet (chainId 97): createProgram -> commitClaim -> settleClaim verified.` |
| `1:50–2:00` | **GitHub** sekmesine geç (`LEAN 4.36.0` 11 teorem tablosu + `6/6` Foundry fuzz). | `11 Lean 4.36.0 theorems (0 sorry, 0 custom axioms) + 6/6 Foundry tests (256 fuzz runs).` |
