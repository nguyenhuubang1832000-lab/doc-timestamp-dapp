# Nhật ký sử dụng AI — DocTimestamp DApp

Ghi nhận quá trình AI hỗ trợ và **sinh viên kiểm soát, rà soát, chỉnh sửa** cho đồ án độc lập *Ứng dụng Blockchain trong chứng thực thời điểm tồn tại và quyền tác giả tài liệu*.

---

## 1. Lịch sử rà soát & chỉnh sửa

| Ngày | Nội dung prompt / yêu cầu | Lỗi / điểm chưa đồng bộ phát hiện | Cách xử lý | Trạng thái |
| :--- | :--- | :--- | :--- | :--- |
| 2026-12-28 | Chọn tên đề tài và điền thông tin Google Sheet tránh trùng lặp | Mô hình kỹ thuật gần với đề tài văn bằng/chứng chỉ | Nhấn mạnh Proof of Existence (Timestamp), client-side SHA-256, chống trùng hash, hoàn tiền thừa | Hoàn tất |
| 2026-12-29 | Tách riêng dự án sạch `doc-timestamp-dapp`, không lẫn file lab cũ | Cần repo độc lập và giao diện chạy tĩnh trên GitHub Pages | Khởi tạo repo git riêng tại `doc-timestamp-dapp`, tạo `DocTimestampRegistry.sol`, `index.html`, tài liệu | Hoàn tất |
| 2026-12-29 | Rà soát triệt để & đồng bộ 100% giữa Contract và Web DApp | 1. Tên hàm chưa khớp spec.<br>2. `verifyDocument` chưa trả về `revokeReason`.<br>3. Cập nhật metadata đang đặt ở Tab 3.<br>4. Chưa tách `readContract` / `writeContract` và chặn mạng Sepolia. | Chuẩn hóa tên hàm, thêm `revokeReason`, chuyển form cập nhật sang Tab 1, tách Provider/Signer và kiểm tra `chainId === 11155111n`. | Hoàn tất |
| 2026-12-30 | Nâng cấp v2.0 (Combo B) theo góp ý giảng viên (hợp đồng bản cũ quá đơn giản) | Cần thêm chiều sâu nghiệp vụ & tính sáng tạo hơn mức CRUD cơ bản | Nâng cấp `DocTimestampRegistry.sol` kế thừa thêm `ERC721` (tự mint NFT chứng chỉ `DTPC` kèm `tokenURI` Base64 on-chain), thêm quản lý phiên bản (`registerNewVersion` + `getVersionHistory`), thêm xác nhận đồng tác giả hai chiều (`confirmCoAuthorship` + `getCoAuthors`), đồng bộ toàn bộ `index.html`. | Hoàn tất (Sinh viên đã kiểm soát) |

---

## 2. Bằng chứng triển khai thật trên Sepolia

- **Mạng:** Ethereum Sepolia Testnet (`chainId = 11155111`)
- **Contract Address v1.0 (bản cũ):** `0x5EE09AAd7fD5eDCA1E64AEDd071ef211AAFeCD2D`
- **Contract Address v2.0 (Combo B — Versioning, Co-Authors, ERC-721 `DTPC`):** `0x7985B6Fa3d99211FeD58f79807e3a9939286041b`
- **Cấu hình build:** Solidity `0.8.26`, EVM `cancun`, Optimizer `200 runs`, `Via IR: true`, phí `0.001 ETH` (`1000000000000000 wei`)
- **Link GitHub Pages:** `https://nguyenhuubang1832000-lab.github.io/doc-timestamp-dapp/`
- **Kết quả test v2.0:**
  - **Luồng 1 (v1 + NFT #1):** Đã đăng ký `0x1111...1111`, `totalDocumentsRegistered = 1`, `tokenURI(1)` hợp lệ.
  - **Luồng 3 (v2 + NFT #2):** Đã nâng cấp `0x2222...2222` nối `parentHash = 0x1111...1111`, `totalDocumentsRegistered = 2`, `verifyDocument` xác nhận `version = 2`, `tokenId = 2`, `rootHash = 0x1111...1111`.
  - **Luồng 2 (co-author) & `revokeRecord`:** Tạm bỏ qua ở lần chạy thử này (giới hạn 1 ví), để lại cho buổi chấm tuần sau.
