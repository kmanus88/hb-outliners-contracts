// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/token/common/ERC2981.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";

/// @title HB Outliners Items - ERC-721 NFT collection for game items (BASE L2)
/// @notice v2: Hardened after security audit (2026-04-07).
/// Each NFT represents a unique in-game item with full attribute metadata.
/// Includes mint fee (~$5 in ETH) and 5% royalties (ERC-2981) for marketplace sales.
contract HelbreathItems is
    ERC721,
    ERC721URIStorage,
    ERC2981,
    AccessControl,
    ReentrancyGuard,
    Pausable
{
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant BRIDGE_ROLE = keccak256("BRIDGE_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    /// @notice Fee required to mint an NFT (~$5 in ETH, adjustable by admin within bounds)
    uint256 public mintFee = 0.0024 ether;

    /// @notice Hard bounds on mintFee — admin can adjust within these limits.
    /// MIN_FEE prevents accidental "free mint" if admin is compromised.
    /// MAX_FEE prevents accidental "DoS mint" if admin is compromised.
    uint256 public constant MIN_MINT_FEE = 0.0005 ether; // ~$1
    uint256 public constant MAX_MINT_FEE = 0.05 ether;   // ~$100

    /// @notice Wallet that receives mint fees
    address public feeReceiver;

    /// @notice Once locked, a token's URI cannot be changed (post-mint immutability).
    /// @dev MED-17 (2026-04-08): URIs are currently immutable by construction —
    /// there is NO external setTokenURI function on this contract, so an admin
    /// cannot rug-pull metadata after mint. This _uriLocked map is a forward-
    /// compat guard: if a future revision adds an admin URI setter, it MUST
    /// check `require(!_uriLocked[tokenId])` so the immutability invariant
    /// holds. The flag is set in mint() at the bottom of the function.
    mapping(uint256 => bool) private _uriLocked;

    event MintFeeChanged(uint256 oldFee, uint256 newFee);
    event FeeReceiverChanged(address indexed oldReceiver, address indexed newReceiver);
    event FeesWithdrawn(address indexed to, uint256 amount);

    constructor(address admin, address _feeReceiver) ERC721("HB Outliners Items", "HBITM") {
        require(admin != address(0), "HelbreathItems: admin is zero");
        require(_feeReceiver != address(0), "HelbreathItems: feeReceiver is zero");

        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(MINTER_ROLE, admin);
        _grantRole(BRIDGE_ROLE, admin);
        _grantRole(PAUSER_ROLE, admin);
        feeReceiver = _feeReceiver;

        // Set default royalty: 5% (500 basis points) to fee receiver
        _setDefaultRoyalty(_feeReceiver, 500);
    }

    /// @notice Mint a new NFT for an exported game item (requires mint fee in ETH)
    /// @param to The player's wallet address
    /// @param tokenId Unique token ID (derived from server_uuid + item_id + nonce)
    /// @param uri HTTPS URL pointing to item metadata JSON
    function mint(address to, uint256 tokenId, string calldata uri)
        external
        payable
        onlyRole(MINTER_ROLE)
        whenNotPaused
        nonReentrant
    {
        require(to != address(0), "HelbreathItems: mint to zero");
        require(msg.value >= mintFee, "HelbreathItems: insufficient mint fee");
        _safeMint(to, tokenId);
        _setTokenURI(tokenId, uri);
        _uriLocked[tokenId] = true;
    }

    /// @notice Burn an NFT when importing back to the game.
    /// @dev Only BRIDGE_ROLE can call. The token owner must have approved the bridge first
    /// via setApprovalForAll(bridgeAddress, true).
    function burn(uint256 tokenId) external onlyRole(BRIDGE_ROLE) whenNotPaused nonReentrant {
        require(_ownerOf(tokenId) != address(0), "HelbreathItems: nonexistent token");
        address owner = ownerOf(tokenId);
        // The bridge must have been approved by the owner. This ensures players have
        // explicitly opted in to the bridge being able to burn their NFTs.
        require(
            isApprovedForAll(owner, msg.sender) ||
            getApproved(tokenId) == msg.sender,
            "HelbreathItems: bridge not approved by owner"
        );
        _burn(tokenId);
    }

    /// @notice Check if a token exists
    function exists(uint256 tokenId) external view returns (bool) {
        return _ownerOf(tokenId) != address(0);
    }

    // ---- Admin functions ----

    /// @notice Update the mint fee (admin only). Bounded by MIN_MINT_FEE and MAX_MINT_FEE
    /// to prevent compromised admin from setting it to 0 (free mints) or astronomical (DoS).
    function setMintFee(uint256 _fee) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_fee >= MIN_MINT_FEE, "HelbreathItems: fee below MIN_MINT_FEE");
        require(_fee <= MAX_MINT_FEE, "HelbreathItems: fee above MAX_MINT_FEE");
        uint256 old = mintFee;
        mintFee = _fee;
        emit MintFeeChanged(old, _fee);
    }

    /// @notice Update the fee receiver address (admin only)
    function setFeeReceiver(address _receiver) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_receiver != address(0), "HelbreathItems: receiver is zero");
        require(_receiver != feeReceiver, "HelbreathItems: receiver unchanged");
        address old = feeReceiver;
        feeReceiver = _receiver;
        _setDefaultRoyalty(_receiver, 500); // Update royalty receiver too
        emit FeeReceiverChanged(old, _receiver);
    }

    /// @notice Withdraw collected mint fees to fee receiver.
    /// @dev Uses CEI pattern + ReentrancyGuard + .call instead of .transfer (gas-future-proof).
    function withdrawFees() external onlyRole(DEFAULT_ADMIN_ROLE) nonReentrant {
        uint256 balance = address(this).balance;
        require(balance > 0, "HelbreathItems: no fees to withdraw");
        // Cache feeReceiver to avoid reading state after external call
        address receiver = feeReceiver;
        (bool ok, ) = payable(receiver).call{value: balance}("");
        require(ok, "HelbreathItems: withdraw failed");
        emit FeesWithdrawn(receiver, balance);
    }

    /// @notice Pause all minting and burning (emergency stop). PAUSER_ROLE only.
    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }

    /// @notice Resume minting and burning. PAUSER_ROLE only.
    function unpause() external onlyRole(PAUSER_ROLE) {
        _unpause();
    }

    // ---- Required overrides ----

    function tokenURI(uint256 tokenId)
        public
        view
        override(ERC721, ERC721URIStorage)
        returns (string memory)
    {
        return super.tokenURI(tokenId);
    }

    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(ERC721, ERC721URIStorage, ERC2981, AccessControl)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
