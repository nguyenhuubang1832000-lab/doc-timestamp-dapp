// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title DocTimestampRegistry
 * @notice He thong dong dau thoi gian (Timestamp) bao ve quyen tac gia va chong dao van tai lieu tren Blockchain.
 * @dev Dac diem ky thuat & bao mat:
 *      - Luu tru off-chain (file goc) & on-chain (SHA-256 hash, timestamp, blockNumber, metadataURI).
 *      - Ho tro tra cuu theo ca ma bam (ID/bytes32) va dia chi vi tac gia (address).
 *      - Phan quyen ro rang: Ownable (Admin thu hoi/chinh phi/rut quy), Tac gia (tao & cap nhat ban ghi cua minh), Public (view mien phi gas).
 *      - Bao mat: CEI (Checks-Effects-Interactions), ReentrancyGuard, custom errors, storage slot packing, gioi han tran phi va hoan tien thua an toan.
 */
contract DocTimestampRegistry is Ownable, ReentrancyGuard {
    // --- CAU TRUC DU LIEU (TOI UU STORAGE SLOT) ---
    struct DocumentRecord {
        bytes32 documentHash;   // Slot 0: 32 bytes (Ma bam SHA-256 cua file tai lieu)
        uint256 timestamp;      // Slot 1: 32 bytes (Moc thoi gian block.timestamp)
        uint256 blockNumber;    // Slot 2: 32 bytes (So hieu khoi ghi nhan)
        address owner;          // Slot 3: 20 bytes (Dia chi vi tac gia / nguoi dang ky)
        bool isRevoked;         // Slot 3: 1 byte   (Trang thai thu hoi - pack cung Slot 3)
        string title;           // Slot 4: Tieu de tai lieu
        string authors;         // Slot 5: Tac gia / thong tin dinh danh
        string metadataURI;     // Slot 6: Duong dan sieu du lieu / IPFS / DOI
        string revokeReason;    // Slot 7: Ly do thu hoi (neu co)
    }

    // --- BIEN TRANG THAI ---
    mapping(bytes32 => DocumentRecord) private _documents;
    mapping(address => bytes32[]) private _ownerDocuments;

    uint256 public registrationFee;
    uint256 public totalDocuments;
    uint256 public constant MAX_REGISTRATION_FEE = 0.05 ether;

    // --- CUSTOM ERRORS ---
    error InsufficientFee(uint256 requiredFee, uint256 sentFee);
    error InvalidDocumentHash();
    error HashAlreadyExists(bytes32 documentHash, uint256 existingTimestamp);
    error DocumentNotFound();
    error NotDocumentOwner();
    error DocumentIsRevoked();
    error AlreadyRevoked();
    error InvalidRecipient();
    error ZeroBalance();
    error WithdrawFailed();
    error FeeExceedsLimit(uint256 attemptedFee, uint256 maxLimit);
    error RefundFailed();

    // --- EVENTS ---
    event DocumentRegistered(
        bytes32 indexed documentHash,
        address indexed owner,
        uint256 timestamp,
        uint256 blockNumber,
        string title
    );

    event FeeCollected(address indexed payer, uint256 amount);
    event MetadataUpdated(bytes32 indexed documentHash, address indexed owner, string newMetadataURI);
    event DocumentRevoked(bytes32 indexed documentHash, address indexed authority, string reason);
    event FeeUpdated(uint256 oldFee, uint256 newFee);
    event FundsWithdrawn(address indexed authority, address indexed recipient, uint256 amount);

    /**
     * @notice Khoi tao hop dong
     * @param initialOwner Dia chi vi quan tri vien (Owner)
     * @param initialFee Muc phi dang ky ban dau (wei). Vi du: 0.001 ether = 1000000000000000
     */
    constructor(address initialOwner, uint256 initialFee)
        Ownable(initialOwner != address(0) ? initialOwner : msg.sender)
    {
        if (initialFee > MAX_REGISTRATION_FEE) {
            revert FeeExceedsLimit(initialFee, MAX_REGISTRATION_FEE);
        }
        registrationFee = initialFee;
    }

    // --- 1. CREATE: DANG KY DONG DAU THOI GIAN ---
    function registerDocument(
        bytes32 documentHash,
        string calldata title,
        string calldata authors,
        string calldata metadataURI
    ) external payable {
        // CHECKS
        if (msg.value < registrationFee) {
            revert InsufficientFee(registrationFee, msg.value);
        }
        if (documentHash == bytes32(0)) {
            revert InvalidDocumentHash();
        }
        if (_documents[documentHash].timestamp != 0) {
            revert HashAlreadyExists(documentHash, _documents[documentHash].timestamp);
        }

        // EFFECTS
        _documents[documentHash] = DocumentRecord({
            documentHash: documentHash,
            timestamp: block.timestamp,
            blockNumber: block.number,
            owner: msg.sender,
            isRevoked: false,
            title: title,
            authors: authors,
            metadataURI: metadataURI,
            revokeReason: ""
        });
        _ownerDocuments[msg.sender].push(documentHash);
        totalDocuments++;

        emit DocumentRegistered(documentHash, msg.sender, block.timestamp, block.number, title);
        if (registrationFee > 0) {
            emit FeeCollected(msg.sender, registrationFee);
        }

        // INTERACTIONS: Hoan tien thua an toan neu nguoi dung gui du ETH
        uint256 excess = msg.value - registrationFee;
        if (excess > 0) {
            (bool refundOk, ) = msg.sender.call{value: excess}("");
            if (!refundOk) {
                revert RefundFailed();
            }
        }
    }

    // --- 2. UPDATE: CAP NHAT SIEU DU LIEU (CHI CHU SO HUU & CHUA BI THU HOI) ---
    function updateMetadataURI(
        bytes32 documentHash,
        string calldata newMetadataURI
    ) external {
        DocumentRecord storage doc = _documents[documentHash];
        if (doc.timestamp == 0) {
            revert DocumentNotFound();
        }
        if (doc.owner != msg.sender) {
            revert NotDocumentOwner();
        }
        if (doc.isRevoked) {
            revert DocumentIsRevoked();
        }

        doc.metadataURI = newMetadataURI;
        emit MetadataUpdated(documentHash, msg.sender, newMetadataURI);
    }

    // --- 3. DELETE (SOFT-DELETE): THU HOI HIEU LUC (CHI OWNER/ADMIN) ---
    function revokeRecord(
        bytes32 documentHash,
        string calldata reason
    ) external onlyOwner {
        DocumentRecord storage doc = _documents[documentHash];
        if (doc.timestamp == 0) {
            revert DocumentNotFound();
        }
        if (doc.isRevoked) {
            revert AlreadyRevoked();
        }

        doc.isRevoked = true;
        doc.revokeReason = reason;
        emit DocumentRevoked(documentHash, msg.sender, reason);
    }

    // --- 4. QUAN TRI PHI & RUT QUY ---
    function setFee(uint256 newFee) external onlyOwner {
        if (newFee > MAX_REGISTRATION_FEE) {
            revert FeeExceedsLimit(newFee, MAX_REGISTRATION_FEE);
        }
        uint256 oldFee = registrationFee;
        registrationFee = newFee;
        emit FeeUpdated(oldFee, newFee);
    }

    function withdrawFees(address payable recipient) external onlyOwner nonReentrant {
        if (recipient == address(0)) {
            revert InvalidRecipient();
        }
        uint256 amount = address(this).balance;
        if (amount == 0) {
            revert ZeroBalance();
        }

        emit FundsWithdrawn(msg.sender, recipient, amount);
        (bool success, ) = recipient.call{value: amount}("");
        if (!success) {
            revert WithdrawFailed();
        }
    }

    // --- 5. VIEW: TRA CUU MIEN PHI GAS (THEO ID/HASH & THEO ADDRESS) ---
    function verifyDocument(bytes32 documentHash)
        external
        view
        returns (
            bool exists,
            address owner,
            uint256 timestamp,
            uint256 blockNumber,
            string memory title,
            string memory authors,
            string memory metadataURI,
            bool isRevoked,
            string memory revokeReason
        )
    {
        DocumentRecord memory doc = _documents[documentHash];
        if (doc.timestamp == 0) {
            return (false, address(0), 0, 0, "", "", "", false, "");
        }
        return (
            true,
            doc.owner,
            doc.timestamp,
            doc.blockNumber,
            doc.title,
            doc.authors,
            doc.metadataURI,
            doc.isRevoked,
            doc.revokeReason
        );
    }

    function getDocument(bytes32 documentHash) external view returns (DocumentRecord memory) {
        DocumentRecord memory doc = _documents[documentHash];
        if (doc.timestamp == 0) {
            revert DocumentNotFound();
        }
        return doc;
    }

    function getDocumentsByOwner(address owner) external view returns (bytes32[] memory) {
        return _ownerDocuments[owner];
    }

    function totalDocumentsRegistered() external view returns (uint256) {
        return totalDocuments;
    }
}
