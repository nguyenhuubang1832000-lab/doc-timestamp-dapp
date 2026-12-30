# DocTimestamp DApp

> **Ứng dụng Blockchain trong chứng thực thời điểm tồn tại và quyền tác giả tài liệu (v2.0 — Combo B)**  
> Đồ án cuối kỳ cá nhân môn **Blockchain và Ứng dụng** — Sinh viên: **Nguyễn Hữu Bằng**

### Điểm nổi bật phiên bản v2.0
- **Phân biệt phiên bản triển khai:**
  - `v1.0` (Sepolia, bản cơ bản): `0x5EE09AAd7fD5eDCA1E64AEDd071ef211AAFeCD2D`
  - `v2.0` (Combo B — Versioning, Co-Authors, ERC-721 `DTPC`): **`0x7985B6Fa3d99211FeD58f79807e3a9939286041b`** (Solidity `0.8.26`, EVM `cancun`, Optimizer `200 runs`, Via IR, phí `0.001 ETH` / `1000000000000000 wei`)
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

## 4. Kết quả kiểm thử thực tế trên Sepolia (v2.0)

- **Luồng 1 (v1 + NFT #1):** Đã đăng ký `0x1111...1111` → `totalDocumentsRegistered = 1`, `tokenURI(1)` trả về JSON Base64 hợp lệ.
- **Luồng 3 (v2 + NFT #2):** Đã nâng cấp `0x2222...2222` nối `parentHash = 0x1111...1111` → `totalDocumentsRegistered = 2`, `verifyDocument` xác nhận `version = 2`, `tokenId = 2`, `rootHash = 0x1111...1111`.
- **Luồng 2 (co-author) & `revokeRecord`:** Tạm bỏ qua ở lần chạy thử này (do giới hạn 1 ví), sẽ kiểm thử đầy đủ trong buổi chấm tuần sau.
