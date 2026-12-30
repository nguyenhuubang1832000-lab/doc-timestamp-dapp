# Đặc tả nghiệp vụ — DocTimestampRegistry (SPEC.md)

- **Đề tài:** Ứng dụng Blockchain trong chứng thực thời điểm tồn tại và quyền tác giả tài liệu
- **Sinh viên thực hiện:** Nguyễn Hữu Bằng
- **Phạm vi:** Smart Contract `DocTimestampRegistry.sol` (v2.0 — Solidity `^0.8.20`, kế thừa `ERC721`, `Ownable`, `ReentrancyGuard`) + Web DApp tĩnh (`index.html`) chạy trên GitHub Pages, mạng thử nghiệm Ethereum **Sepolia**.
- **Tính năng nâng cao (Combo B):** Quản lý phiên bản (`registerNewVersion`, `getVersionHistory`), Xác nhận đồng tác giả hai chiều (`confirmCoAuthorship`, `getCoAuthors`), Chứng chỉ NFT ERC-721 (`DTPC`) kèm `tokenURI` Base64 JSON on-chain.

---

## 1. Bối cảnh & Mục tiêu bài toán
Trong môi trường học thuật và sáng tạo nội dung, việc chứng minh thời điểm tồn tại ban đầu của tài liệu số (báo cáo, luận văn, bản thiết kế, bài nghiên cứu) dễ xảy ra tranh chấp. Hệ thống **DocTimestamp** cung cấp cơ chế *Proof of Existence* bất biến trên Blockchain, đảm bảo không lộ file gốc trước khi công bố.

## 2. Đối tượng sử dụng & Phân quyền
| Vai trò | Quyền hạn |
| :--- | :--- |
| **Quản trị viên (`onlyOwner`)** | Thu hồi tài liệu (`revokeRecord`), thay đổi phí đăng ký (`setFee` ≤ `MAX_REGISTRATION_FEE`), rút quỹ dịch vụ (`withdrawFees`). |
| **Tác giả (`doc.owner`)** | Đăng ký đóng dấu thời gian (`registerDocument`), cập nhật `metadataURI` cho tài liệu do chính ví mình sở hữu khi chưa bị thu hồi (`updateMetadataURI`). |
| **Công khai (Public)** | Tra cứu, xác thực theo mã băm (`verifyDocument`) hoặc theo địa chỉ ví (`getDocumentsByOwner`) miễn phí gas (`view`). |

## 3. Ranh giới dữ liệu On-chain vs Off-chain
- **Off-chain:** File tài liệu gốc (PDF, Word, ảnh, dữ liệu...), nội dung chi tiết và bản tóm tắt đầy đủ. File được băm SHA-256 ngay tại trình duyệt bằng Web Crypto API (`crypto.subtle.digest`) và **không tải lên máy chủ**.
- **On-chain (`DocumentRecord`):**
  - `documentHash` (`bytes32`): Mã băm SHA-256 duy nhất.
  - `timestamp` (`uint256`), `blockNumber` (`uint256`): Mốc thời gian và số khối ghi nhận.
  - `owner` (`address`), `isRevoked` (`bool`): Ví chủ sở hữu & trạng thái hiệu lực (đóng gói chung 1 storage slot).
  - `title`, `authors`, `metadataURI`, `revokeReason` (`string`): Siêu dữ liệu ngắn gọn và lý do thu hồi (nếu có).
  - `_ownerDocuments` (`mapping(address => bytes32[])`): Chỉ mục tra cứu theo địa chỉ ví.

## 4. Các chức năng & Quy tắc nghiệp vụ
1. **Đăng ký (`registerDocument`):** Bắt buộc `msg.value >= registrationFee`, `documentHash != 0x0`, chưa từng tồn tại (`HashAlreadyExists`). Tự động hoàn phần ETH nạp thừa theo chuẩn CEI.
2. **Cập nhật (`updateMetadataURI`):** Chỉ `doc.owner` mới sửa được và tài liệu phải chưa bị thu hồi (`DocumentIsRevoked`).
3. **Thu hồi (`revokeRecord`):** Soft-delete bởi `onlyOwner`, đặt `isRevoked = true` và lưu `revokeReason` (lịch sử trên chuỗi vẫn bất biến).
4. **Tra cứu (`verifyDocument`, `getDocument`, `getDocumentsByOwner`):** Hàm `view`, miễn phí gas, trả đầy đủ trạng thái (`Hợp lệ` / `Đã thu hồi` kèm lý do / `Chưa tồn tại`).
5. **Quản trị phí & rút quỹ (`setFee`, `withdrawFees`):** Giới hạn trần `MAX_REGISTRATION_FEE = 0.05 ether`; rút quỹ dùng `nonReentrant` và `.call{value: amount}("")`.

## 5. Bảo mật & Tối ưu Gas
- Kế thừa OpenZeppelin `Ownable` và `ReentrancyGuard`.
- Tuân thủ Checks-Effects-Interactions (CEI) trong mọi hàm có chuyển ETH.
- Dùng Custom Errors thay vì chuỗi `require` dài và phát sự kiện có `indexed`.
- Lưu trữ `address owner` (20 bytes) + `bool isRevoked` (1 byte) chung 1 Storage Slot.

## 6. Môi trường triển khai & Giới hạn
- **Mạng:** Ethereum Sepolia Testnet (`chainId = 11155111`).
- **Contract Address:**
  - `v1.0` (đã deploy): `0x5EE09AAd7fD5eDCA1E64AEDd071ef211AAFeCD2D`
  - `v2.0` (Combo B — đã deploy Sepolia): **`0x7985B6Fa3d99211FeD58f79807e3a9939286041b`** (Solidity `0.8.26`, EVM `cancun`, Optimizer `200 runs`, Via IR, phí `0.001 ETH`).
- **Frontend:** Thuần tĩnh (`./index.html`), triển khai trên GitHub Pages (`main` / `root`), kết nối MetaMask qua Ethers.js v6.
- **Giới hạn bảo mật:**
  - Không lưu trữ file gốc trên chuỗi; phí và địa chỉ hợp đồng chỉ phục vụ demo học thuật trên testnet.
  - **Chuyển nhượng NFT ERC-721 (`DTPC`) không tự động ghi đè `doc.owner` (quyền tác giả gốc):** quyền cập nhật metadata/tạo phiên bản mới vẫn gắn cố định với ví tác giả đăng ký ban đầu để tránh mất quyền kiểm soát tài liệu gốc.
