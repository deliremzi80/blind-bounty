# BlindBounty — Video Çekim Planı (2 Dakika, Ses Şart Değil)

**Kayıt Başlat:** `Win + G` (Xbox Game Bar) veya `Win + Shift + S` → Video  
**Çözünürlük:** Tam ekran tarayıcı, zoom `%100`.

### Kayıttan Önce Aç (3 Sekme)
- **Sekme 1:** `https://deliremzi80.github.io/blind-bounty/`
- **Sekme 2:** `https://testnet.bscscan.com/address/0x97c05E48559753DA3a3B2fDD1c04cF8d78939b59`
- **Sekme 3:** `https://github.com/deliremzi80/blind-bounty`

---

### Adım Adım Çekim (Fare Hareketi + Ne Bekleyeceksin)

1. **`0:00 – 0:12` | Sekme 1 (Açılış)**
   - **Yap:** Hiçbir şeye tıklama, mouse ile üstteki yeşil **`What is BlindBounty?`** kutusu ve mavi **BSC Testnet TX link şeridinin** üzerinde gezdir.
   - **Ekranda:** Proje adı, ne işe yaradığı, canlı kontrat linkleri.
   - **Alt yazı (EN):** `BlindBounty: Front-run-proof bug bounty escrow with Zama FHE + Lean 4 proofs.`

2. **`0:12 – 0:25` | Sekme 1 (Cüzdan Bağla)**
   - **Yap:** Sağ üstteki **`Connect MetaMask (BSC Testnet)`** butonuna tıkla → onayla.
   - **Ekranda:** Yeşil bildirim (`WALLET CONNECTED · 0x... · tBNB`) + adres `Researcher Address` kutusuna otomatik dolacak.
   - **Alt yazı (EN):** `Connect MetaMask on BSC Testnet (chainId 97).`

3. **`0:25 – 0:40` | Sekme 1 (Şifreli Program Aç)**
   - **Yap:** Sol karttaki **`Create Encrypted Program`** butonuna tıkla *(10000 kalsın)*.
   - **Ekranda:** Üstteki 3 kutuda **`enc_0x...`** şifreli kodlar + yeşil `PROGRAM CREATED` bandı. *(Kimse kasadaki gerçek parayı göremez!)*
   - **Alt yazı (EN):** `Sponsor locks encrypted euint64 budget. Public only sees ciphertext handles.`

4. **`0:40 – 1:00` | Sekme 1 (İlk Kayıt + Kopyacıyı Engelle)**
   - **Yap:**
     1. Sağ kartta **`Commit Encrypted Claim`** butonuna tıkla *(4000 kalsın)*. → Yeşil `CLAIM #1 COMMITTED` bandı çıkar.
     2. Hemen altındaki **`Simulate Frontrunner Copy`** butonuna tıkla.
   - **Ekranda:** **Kırmızı `FRONT-RUNNER BLOCKED!`** bandı çıkar (`ProofAlreadyCommittedEarlier(#1)`).
   - **Alt yazı (EN):** `First commit wins. A copycat submitting the same proof hash is blocked.`

5. **`1:00 – 1:25` | Sekme 1 (Şifreli Ödeme + Bütçe Aşımı Testi)**
   - **Yap:**
     1. Alttaki tabloda `#1` satırındaki **`Settle (FHE)`** butonuna tıkla. → Yeşil `SETTLED CONFIDENTIALY` bandı çıkar.
     2. Sağ karttaki `Requested cUSDT` kutusuna **`99999`** yaz, **`PoC / Lean 4 Proof Text`** sonuna `2` ekle *(yeni kanıt olsun)* → **`Commit Encrypted Claim`** tıkla.
     3. Tabloda `#2` satırındaki **`Settle (FHE)`** butonuna tıkla. → **Sarı `OVER BUDGET · paid 0, NO revert, NO leak!`** bandı çıkar.
   - **Alt yazı (EN):** `Branchless FHE.select pays 0 on over-budget claims without leaking remaining pool.`

6. **`1:25 – 1:40` | Sekme 1 (Yetkili Görünümü Aç)**
   - **Yap:** Sol karttaki **`Toggle Sponsor View (EIP-712)`** butonuna tıkla.
   - **Ekranda:** `enc_0x...` kodları gerçek sayılara döner (`10,000 cUSDT`, `6,000 cUSDT` kaldı, `4,000 cUSDT` ödendi, `#2` = `0`). `Conservation Invariant: VERIFIED`.
   - **Alt yazı (EN):** `Only authorized EIP-712 decryption reveals plaintext balances.`

7. **`1:40 – 1:52` | Sekme 2 (BscScan Testnet)**
   - **Yap:** BscScan sekmesine geç, sayfayı hafif aşağı kaydır.
   - **Ekranda:** **`0x97c0...9b59`** kontratı ve 3 başarılı işlem (`status: Success`).
   - **Alt yazı (EN):** `Verified live deployment & end-to-end TX lifecycle on BSC Testnet.`

8. **`1:52 – 2:00` | Sekme 3 (GitHub)**
   - **Yap:** GitHub sekmesine geç, `README.md` ve `PROOF_COVERAGE.md` görünürken kaydı durdur.
   - **Alt yazı (EN):** `11 Lean 4.36.0 theorems (0 sorry) + 6/6 Foundry tests (256 fuzz runs).`
