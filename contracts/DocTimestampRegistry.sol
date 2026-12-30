// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Base64.sol";
import "@openzeppelin/contracts/utils/Strings.sol";

/**
 * @title DocTimestampRegistry (v2.0 - Combo B)
 * @notice He thong dong dau thoi gian (Timestamp) bao ve quyen tac gia tren Blockchain,
 *         tich hop 3 tinh nang nang cao:
 *         1. Quan ly phien ban tai lieu (v1 -> v2 -> v3) qua parentHash & rootHash.
 *         2. Dong tac gia xac nhan hai chieu (Co-Authors On-chain Verification).
 *         3. Tu dong phat hanh Chung chi NFT ERC-721 (Proof-of-Authorship) kem tokenURI on-chain.
 */
contract DocTimestampRegistry is ERC721, Ownable, ReentrancyGuard {
    using Strings for uint256;
    using Strings for address;

    // --- CAU TRUC DU LIEU ---
    struct DocumentRecord {
        bytes32 documentHash;   // Ma bam SHA-256 cua tai lieu (32 bytes)
        bytes32 parentHash;     // 0x0 neu la phien ban goc v1; nguoc lai tro ve ban truoc
        bytes32 rootHash;       // Hash cua phien ban goc v1 de gom nhom lich su phien ban
        uint256 version;        // So thu tu phien ban (1, 2, 3...)
        uint256 tokenId;        // ID cua NFT chung chi quyen tac gia ERC-721
        uint256 timestamp;      // Moc thoi gian block.timestamp
        uint256 blockNumber;    // So hieu khoi ghi nhan
        address owner;          // Dia chi vi tac gia chinh
        bool isRevoked;         // Trang thai thu hoi
        string title;           // Tieu de tai lieu
        string authors;         // Ten tac gia / nhom tac gia
        string metadataURI;     // Duong dan sieu du lieu off-chain (IPFS / DOI)
        string revokeReason;    // Ly do thu hoi (neu co)
    }

    // --- BIEN TRANG THAI ---
    mapping(bytes32 => DocumentRecord) private _documents;
    mapping(address => bytes32[]) private _ownerDocuments;
    mapping(bytes32 => bytes32[]) private _versionHistory; // rootHash -> [v1, v2, v3...]
    mapping(uint256 => bytes32) private _tokenToDoc;       // tokenId -> documentHash

    // Dong tac gia
    mapping(bytes32 => address[]) private _coAuthors;
    mapping(bytes32 => mapping(address => bool)) private _isListedCoAuthor;
    mapping(bytes32 => mapping(address => bool)) private _coAuthorConfirmed;

    uint256 public registrationFee;
    uint256 public totalDocuments;
    uint256 private _nextTokenId = 1;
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
    error NotCoAuthor();
    error AlreadyConfirmed();
    error InvalidParent();

    // --- EVENTS ---
    event DocumentRegistered(
        bytes32 indexed documentHash,
        address indexed owner,
        uint256 indexed tokenId,
        uint256 timestamp,
        uint256 version,
        string title
    );

    event VersionCreated(
        bytes32 indexed rootHash,
        bytes32 indexed parentHash,
        bytes32 indexed newHash,
        uint256 version,
        uint256 tokenId
    );

    event CoAuthorInvited(bytes32 indexed documentHash, address indexed coAuthor);
    event CoAuthorConfirmed(bytes32 indexed documentHash, address indexed coAuthor, uint256 timestamp);

    event FeeCollected(address indexed payer, uint256 amount);
    event MetadataUpdated(bytes32 indexed documentHash, address indexed owner, string newMetadataURI);
    event DocumentRevoked(bytes32 indexed documentHash, address indexed authority, string reason);
    event FeeUpdated(uint256 oldFee, uint256 newFee);
    event FundsWithdrawn(address indexed authority, address indexed recipient, uint256 amount);

    constructor(address initialOwner, uint256 initialFee)
        ERC721("DocTimestamp Certificate", "DTPC")
        Ownable(initialOwner != address(0) ? initialOwner : msg.sender)
    {
        if (initialFee > MAX_REGISTRATION_FEE) {
            revert FeeExceedsLimit(initialFee, MAX_REGISTRATION_FEE);
        }
        registrationFee = initialFee;
    }

    // --- 1. CREATE: DANG KY TAI LIEU GOC (v1) + CO-AUTHORS + MINT NFT ---
    function registerDocument(
        bytes32 documentHash,
        string calldata title,
        string calldata authors,
        string calldata metadataURI,
        address[] calldata coAuthors
    ) external payable {
        _createRecord(
            documentHash,
            bytes32(0),
            documentHash,
            1,
            title,
            authors,
            metadataURI,
            coAuthors
        );
    }

    // --- 2. VERSIONING: DANG KY PHIEN BAN MOI (v2, v3...) + MINT NFT ---
    function registerNewVersion(
        bytes32 parentHash,
        bytes32 newDocumentHash,
        string calldata title,
        string calldata authors,
        string calldata metadataURI,
        address[] calldata coAuthors
    ) external payable {
        DocumentRecord storage parent = _documents[parentHash];
        if (parent.timestamp == 0) revert InvalidParent();
        if (parent.owner != msg.sender) revert NotDocumentOwner();
        if (parent.isRevoked) revert DocumentIsRevoked();

        uint256 nextVer = _versionHistory[parent.rootHash].length + 1;

        _createRecord(
            newDocumentHash,
            parentHash,
            parent.rootHash,
            nextVer,
            title,
            authors,
            metadataURI,
            coAuthors
        );

        emit VersionCreated(parent.rootHash, parentHash, newDocumentHash, nextVer, _nextTokenId - 1);
    }

    function _createRecord(
        bytes32 documentHash,
        bytes32 parentHash,
        bytes32 rootHash,
        uint256 version,
        string calldata title,
        string calldata authors,
        string calldata metadataURI,
        address[] calldata coAuthors
    ) internal {
        // CHECKS
        if (msg.value < registrationFee) revert InsufficientFee(registrationFee, msg.value);
        if (documentHash == bytes32(0)) revert InvalidDocumentHash();
        if (_documents[documentHash].timestamp != 0) {
            revert HashAlreadyExists(documentHash, _documents[documentHash].timestamp);
        }

        // EFFECTS
        uint256 tokenId = _nextTokenId++;
        _documents[documentHash] = DocumentRecord({
            documentHash: documentHash,
            parentHash: parentHash,
            rootHash: rootHash,
            version: version,
            tokenId: tokenId,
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
        _versionHistory[rootHash].push(documentHash);
        _tokenToDoc[tokenId] = documentHash;
        totalDocuments++;

        // Luu danh sach dong tac gia (loai bo trung lap & address(0))
        for (uint256 i = 0; i < coAuthors.length; i++) {
            address co = coAuthors[i];
            if (co != address(0) && co != msg.sender && !_isListedCoAuthor[documentHash][co]) {
                _isListedCoAuthor[documentHash][co] = true;
                _coAuthors[documentHash].push(co);
                emit CoAuthorInvited(documentHash, co);
            }
        }

        emit DocumentRegistered(documentHash, msg.sender, tokenId, block.timestamp, version, title);
        if (registrationFee > 0) {
            emit FeeCollected(msg.sender, registrationFee);
        }

        // INTERACTIONS: Mint NFT chung chi ERC-721 + Hoan tien thua
        _safeMint(msg.sender, tokenId);

        uint256 excess = msg.value - registrationFee;
        if (excess > 0) {
            (bool refundOk, ) = msg.sender.call{value: excess}("");
            if (!refundOk) revert RefundFailed();
        }
    }

    // --- 3. CO-AUTHORS: XAC NHAN DONG TAC GIA HAI CHIEU ---
    function confirmCoAuthorship(bytes32 documentHash) external {
        DocumentRecord storage doc = _documents[documentHash];
        if (doc.timestamp == 0) revert DocumentNotFound();
        if (doc.isRevoked) revert DocumentIsRevoked();
        if (!_isListedCoAuthor[documentHash][msg.sender]) revert NotCoAuthor();
        if (_coAuthorConfirmed[documentHash][msg.sender]) revert AlreadyConfirmed();

        _coAuthorConfirmed[documentHash][msg.sender] = true;
        emit CoAuthorConfirmed(documentHash, msg.sender, block.timestamp);
    }

    // --- 4. UPDATE: CAP NHAT METADATA (CHI CHU SO HUU & CHUA THU HOI) ---
    function updateMetadataURI(bytes32 documentHash, string calldata newMetadataURI) external {
        DocumentRecord storage doc = _documents[documentHash];
        if (doc.timestamp == 0) revert DocumentNotFound();
        if (doc.owner != msg.sender) revert NotDocumentOwner();
        if (doc.isRevoked) revert DocumentIsRevoked();

        doc.metadataURI = newMetadataURI;
        emit MetadataUpdated(documentHash, msg.sender, newMetadataURI);
    }

    // --- 5. DELETE (SOFT-DELETE): THU HOI (CHI OWNER/ADMIN) ---
    function revokeRecord(bytes32 documentHash, string calldata reason) external onlyOwner {
        DocumentRecord storage doc = _documents[documentHash];
        if (doc.timestamp == 0) revert DocumentNotFound();
        if (doc.isRevoked) revert AlreadyRevoked();

        doc.isRevoked = true;
        doc.revokeReason = reason;
        emit DocumentRevoked(documentHash, msg.sender, reason);
    }

    // --- 6. QUAN TRI PHI & RUT QUY ---
    function setFee(uint256 newFee) external onlyOwner {
        if (newFee > MAX_REGISTRATION_FEE) revert FeeExceedsLimit(newFee, MAX_REGISTRATION_FEE);
        uint256 oldFee = registrationFee;
        registrationFee = newFee;
        emit FeeUpdated(oldFee, newFee);
    }

    function withdrawFees(address payable recipient) external onlyOwner nonReentrant {
        if (recipient == address(0)) revert InvalidRecipient();
        uint256 amount = address(this).balance;
        if (amount == 0) revert ZeroBalance();

        emit FundsWithdrawn(msg.sender, recipient, amount);
        (bool success, ) = recipient.call{value: amount}("");
        if (!success) revert WithdrawFailed();
    }

    // --- 7. VIEW FUNCTIONS (MIEN PHI GAS) ---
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
            string memory revokeReason,
            uint256 version,
            uint256 tokenId,
            bytes32 rootHash
        )
    {
        DocumentRecord memory doc = _documents[documentHash];
        if (doc.timestamp == 0) {
            return (false, address(0), 0, 0, "", "", "", false, "", 0, 0, bytes32(0));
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
            doc.revokeReason,
            doc.version,
            doc.tokenId,
            doc.rootHash
        );
    }

    function getDocument(bytes32 documentHash) external view returns (DocumentRecord memory) {
        DocumentRecord memory doc = _documents[documentHash];
        if (doc.timestamp == 0) revert DocumentNotFound();
        return doc;
    }

    function getDocumentsByOwner(address owner) external view returns (bytes32[] memory) {
        return _ownerDocuments[owner];
    }

    function getVersionHistory(bytes32 documentHash) external view returns (bytes32[] memory) {
        DocumentRecord memory doc = _documents[documentHash];
        if (doc.timestamp == 0) return new bytes32[](0);
        return _versionHistory[doc.rootHash];
    }

    function getCoAuthors(bytes32 documentHash)
        external
        view
        returns (address[] memory addrs, bool[] memory confirmed)
    {
        address[] memory list = _coAuthors[documentHash];
        bool[] memory flags = new bool[](list.length);
        for (uint256 i = 0; i < list.length; i++) {
            flags[i] = _coAuthorConfirmed[documentHash][list[i]];
        }
        return (list, flags);
    }

    function getDocHashByTokenId(uint256 tokenId) external view returns (bytes32) {
        return _tokenToDoc[tokenId];
    }

    function totalDocumentsRegistered() external view returns (uint256) {
        return totalDocuments;
    }

    // --- 8. ERC-721 ON-CHAIN METADATA (BASE64 JSON) ---
    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        bytes32 docHash = _tokenToDoc[tokenId];
        if (docHash == bytes32(0)) revert DocumentNotFound();
        DocumentRecord memory doc = _documents[docHash];

        string memory statusText = doc.isRevoked ? "Revoked" : "Valid";
        string memory json = string(
            abi.encodePacked(
                '{"name":"DocTimestamp Certificate #', tokenId.toString(),
                '","description":"On-chain Proof-of-Authorship & Timestamp Certificate for ', _escapeJson(doc.title),
                '","attributes":[',
                '{"trait_type":"Version","value":"v', doc.version.toString(), '"},',
                '{"trait_type":"Status","value":"', statusText, '"},',
                '{"trait_type":"Timestamp","value":"', doc.timestamp.toString(), '"},',
                '{"trait_type":"Author","value":"', doc.owner.toHexString(), '"}',
                ']}'
            )
        );
        return string(abi.encodePacked("data:application/json;base64,", Base64.encode(bytes(json))));
    }

    function _escapeJson(string memory input) internal pure returns (string memory) {
        bytes memory src = bytes(input);
        bytes memory out = new bytes(src.length * 2);
        uint256 j = 0;
        for (uint256 i = 0; i < src.length; i++) {
            bytes1 c = src[i];
            if (c == '"' || c == '\\') {
                out[j++] = '\\';
                out[j++] = c;
            } else if (c == '\n') {
                out[j++] = '\\';
                out[j++] = 'n';
            } else if (c == '\r') {
                out[j++] = '\\';
                out[j++] = 'r';
            } else if (c == '\t') {
                out[j++] = '\\';
                out[j++] = 't';
            } else {
                out[j++] = c;
            }
        }
        bytes memory trimmed = new bytes(j);
        for (uint256 k = 0; k < j; k++) {
            trimmed[k] = out[k];
        }
        return string(trimmed);
    }
}
