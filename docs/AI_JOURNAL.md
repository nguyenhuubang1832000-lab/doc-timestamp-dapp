# Nhật ký sử dụng AI — DocTimestamp DApp

Ghi nhận quá trình AI hỗ trợ và **sinh viên kiểm soát, rà soát, chỉnh sửa** cho đồ án độc lập *Ứng dụng Blockchain trong chứng thực thời điểm tồn tại và quyền tác giả tài liệu*.

---

## 1. Lịch sử rà soát & chỉnh sửa

| Ngày | Nội dung prompt / yêu cầu | Lỗi / điểm chưa đồng bộ phát hiện | Cách xử lý | Trạng thái |
| :--- | :--- | :--- | :--- | :--- |
| 2026-12-28 | Chọn tên đề tài và điền thông tin Google Sheet tránh trùng lặp | Mô hình kỹ thuật gần với đề tài văn bằng/chứng chỉ | Nhấn mạnh Proof of Existence (Timestamp), client-side SHA-256, chống trùng hash, hoàn tiền thừa | Hoàn tất |
| 2026-12-29 | Tách riêng dự án sạch `doc-timestamp-dapp`, không lẫn file lab cũ | Cần repo độc lập và giao diện chạy tĩnh trên GitHub Pages | Khởi tạo repo git riêng tại `doc-timestamp-dapp`, tạo `DocTimestampRegistry.sol`, `index.html`, tài liệu | Hoàn tất |
| 2026-12-29 | Rà soát triệt để & đồng bộ 100% giữa Contract và Web DApp | 1. Tên hàm chưa khớp spec (`updateMetadata` vs `updateMetadataURI`, `revokeDocument` vs `revokeRecord`, `setRegistrationFee` vs `setFee`).<br>2. `verifyDocument` chưa trả về `revokeReason` nên Tab 2 không hiện lý do thu hồi.<br>3. Cập nhật metadata đang đặt ở Tab 3 thay vì Tab 1.<br>4. Chưa tách `readContract` / `writeContract` và chưa chặn cứng mạng Sepolia. | 1. Chuẩn hóa tên hàm trong `DocTimestampRegistry.sol` và đồng bộ ABI trong `index.html`.<br>2. Bổ sung `revokeReason` vào `verifyDocument`.<br>3. Đưa form cập nhật metadata sang Tab 1.<br>4. Tách `readContract` (Provider) & `writeContract` (Signer), kiểm tra `chainId === 11155111n`, thêm hàm `formatTxError` thân thiện. | Hoàn tất (Sinh viên đã kiểm soát) |

---

## 2. Bằng chứng triển khai thật trên Sepolia (Sinh viên điền sau khi deploy)

- **Mạng:** Ethereum Sepolia Testnet (`chainId = 11155111`)
- **Contract Address:** `0x... (dán sau khi deploy trên Remix)`
- **Link GitHub Pages:** `https://<username>.github.io/<repo-moi>/`
- **TxHash Deploy:** `0x...`
- **TxHash Đăng ký tài liệu mẫu (`registerDocument`):** `0x...`
- **TxHash Cập nhật metadata (`updateMetadataURI`):** `0x...`
- **TxHash Thu hồi (`revokeRecord`):** `0x...`
- **TxHash Rút quỹ (`withdrawFees`):** `0x...`
