# DocTimestamp DApp

> **Ứng dụng Blockchain trong chứng thực thời điểm tồn tại và quyền tác giả tài liệu (v2.0 — Combo B)**  
> Đồ án cuối kỳ cá nhân môn **Blockchain và Ứng dụng** — Sinh viên: **Nguyễn Hữu Bằng**

### Điểm nổi bật phiên bản v2.0
- **Phân biệt phiên bản triển khai:**
  - `v1.0` (Sepolia, bản cơ bản): `0x5EE09AAd7fD5eDCA1E64AEDd071ef211AAFeCD2D`
  - `v2.0` (Combo B — Versioning, Co-Authors, ERC-721 `DTPC`): cập nhật địa chỉ sau khi deploy trên Remix.
- **Quản lý phiên bản tài liệu (`v1 → v2 → v3`):** Đăng ký bản sửa đổi liên kết qua `parentHash` / `rootHash`, xem toàn bộ lịch sử tiến hóa của tài liệu.
- **Đồng tác giả xác nhận hai chiều:** Tác giả chính mời ví đồng tác giả; chỉ khi từng ví tự ký `confirmCoAuthorship(docHash)` mới hiển thị **Đã xác nhận** on-chain.
- **Chứng chỉ NFT ERC-721 tự động (`DTPC`):** Mỗi tài liệu đăng ký tự động mint 1 NFT chứng nhận kèm `tokenURI` Base64 JSON hoàn toàn on-chain. *(Lưu ý bảo mật: chuyển NFT không tự ghi đè `doc.owner` — quyền tác giả gốc.)*

---

## 1. Cấu trúc dự án độc lập

```text
doc-timestamp-dapp/
├── contracts/
│   └── DocTimestampRegistry.sol   # Smart Contract Solidity ^0.8.20 (Ownable, ReentrancyGuard)
├── docs/
│   ├── SPEC.md                    # Đặc tả 6 phần (on-chain vs off-chain)
│   └── AI_JOURNAL.md              # Nhật ký rà soát & lưu bằng chứng deploy
├── index.html                     # Web DApp tĩnh (GitHub Pages, Ethers.js v6, Web Crypto SHA-256)
├── server.js                      # (Tùy chọn) chạy preview local
├── .gitignore
└── README.md
```

---

## 2. Hướng dẫn triển khai Smart Contract trên Remix (Sepolia)

1. Mở [Remix IDE](https://remix.ethereum.org), tạo file `DocTimestampRegistry.sol` và dán toàn bộ mã nguồn từ `contracts/DocTimestampRegistry.sol`.
2. Tab **Solidity Compiler**: chọn phiên bản `0.8.20` → nhấn **Compile**.
3. Tab **Deploy & Run Transactions**:
   - Environment: `Injected Provider - MetaMask` (đảm bảo ví đang ở mạng **Sepolia Testnet**).
   - Constructor:
     - `initialOwner`: địa chỉ ví Admin của bạn.
     - `initialFee`: `1000000000000000` (0.001 ETH) hoặc `0` nếu muốn demo miễn phí.
   - Nhấn **Deploy** → xác nhận trên MetaMask → sao chép **Contract Address**.
4. Mở giao diện Web DApp → **Tab 3 (Quản trị & Cấu hình)** → dán **Contract Address** → nhấn **Lưu & Tải trạng thái hợp đồng**.

---

## 3. Deploy giao diện tĩnh lên GitHub Pages

```bash
cd c:\SmartContractLab\doc-timestamp-dapp
git status
git remote -v
git add .
git commit -m "feat: hoan thien DocTimestamp DApp doc lap"
git push -u origin main
```

Sau khi push lên repo GitHub mới:
1. Vào **Settings → Pages → Build and deployment**.
2. Chọn Source: **Deploy from a branch**, Branch: **`main` / `(root)`** → nhấn **Save**.
3. Đợi ~1 phút để nhận URL công khai `https://<username>.github.io/<repo-moi>/`.

---

## 4. Kịch bản kiểm thử bắt buộc (Test Evidence)

1. **Chống trùng hash (`HashAlreadyExists`):**
   - Tab 1: Chọn 1 file → Đăng ký thành công.
   - Đăng ký lại **chính file đó** → giao diện phải báo lỗi: *"Tài liệu (mã băm SHA-256) này đã được đăng ký trước đó."*
2. **Thu hồi tài liệu (`revokeRecord`):**
   - Tab 3 (ví Owner): nhập mã băm + lý do thu hồi → nhấn **Thu hồi tài liệu**.
   - Tab 2: tra cứu lại mã băm → phải hiện badge **Đã thu hồi** kèm đúng lý do.
3. **Rút quỹ (`withdrawFees`):**
   - Tab 3 (ví Owner): nhập địa chỉ ví nhận → nhấn **Rút toàn bộ quỹ**.
   - Kiểm tra số dư ví nhận tăng và TxHash trên Sepolia Etherscan.
