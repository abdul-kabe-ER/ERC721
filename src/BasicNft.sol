// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Receiver interface jo safeTransferFrom ke waqt contract par check hota hai.
interface IERC721Receiver {
    function onERC721Received(address operator, address from, uint256 tokenId, bytes calldata data)
        external
        returns (bytes4);
}

/**
 * @title BasicNft
 * @author Saylani Blockchain Bootcamp
 * @notice Mukammal basic ERC721 NFT, bina kisi external library ke (OpenZeppelin nahi).
 * @dev Patrick Collins style: custom errors, events, saaf state variables (s_ prefix),
 *      aur har function par NatSpec. Har token unique hai (non-fungible), us ka ek owner
 *      aur ek tokenURI (metadata ka link, masalan IPFS) hota hai.
 */
contract BasicNft {
    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/
    error BasicNft__ZeroAddress();
    error BasicNft__TokenDoesNotExist(uint256 tokenId);
    error BasicNft__NotOwnerNorApproved(address caller, uint256 tokenId);
    error BasicNft__TransferFromIncorrectOwner(address from, uint256 tokenId);
    error BasicNft__ApproveToCurrentOwner();
    error BasicNft__UnsafeRecipient(address to);

    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/
    event Transfer(address indexed from, address indexed to, uint256 indexed tokenId);
    event Approval(address indexed owner, address indexed approved, uint256 indexed tokenId);
    event ApprovalForAll(address indexed owner, address indexed operator, bool approved);

    /*//////////////////////////////////////////////////////////////
                            STATE VARIABLES
    //////////////////////////////////////////////////////////////*/
    string public name;
    string public symbol;

    uint256 private s_tokenCounter;
    mapping(uint256 tokenId => address owner) private s_owners;
    mapping(address owner => uint256 balance) private s_balances;
    mapping(uint256 tokenId => address approved) private s_tokenApprovals;
    mapping(address owner => mapping(address operator => bool)) private s_operatorApprovals;
    mapping(uint256 tokenId => string uri) private s_tokenUris;

    /*//////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/
    constructor(string memory name_, string memory symbol_) {
        name = name_;
        symbol = symbol_;
    }

    /*//////////////////////////////////////////////////////////////
                               MINT
    //////////////////////////////////////////////////////////////*/
    /**
     * @notice Naya NFT mint karo. Token id counter se barhta hai (0, 1, 2, ...).
     * @param to Jis address ko NFT milega (zero address nahi ho sakta).
     * @param uri Token ki metadata URI (masalan "ipfs://...").
     * @return tokenId Naye mint hue token ki id.
     */
    function mint(address to, string memory uri) external returns (uint256 tokenId) {
        if (to == address(0)) revert BasicNft__ZeroAddress();
        tokenId = s_tokenCounter;
        s_tokenCounter++;
        s_owners[tokenId] = to;
        s_balances[to] += 1;
        s_tokenUris[tokenId] = uri;
        emit Transfer(address(0), to, tokenId);
    }

    /*//////////////////////////////////////////////////////////////
                            VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/
    /// @notice Token ka owner kon hai. Token exist na kare to revert.
    function ownerOf(uint256 tokenId) public view returns (address) {
        address owner = s_owners[tokenId];
        if (owner == address(0)) revert BasicNft__TokenDoesNotExist(tokenId);
        return owner;
    }

    /// @notice Ek address ke paas kitne NFTs hain.
    function balanceOf(address owner) external view returns (uint256) {
        if (owner == address(0)) revert BasicNft__ZeroAddress();
        return s_balances[owner];
    }

    /// @notice Token ki metadata URI. Token exist na kare to revert.
    function tokenURI(uint256 tokenId) external view returns (string memory) {
        _requireExists(tokenId);
        return s_tokenUris[tokenId];
    }

    /// @notice Ab tak kitne tokens mint hue (total supply).
    function totalSupply() external view returns (uint256) {
        return s_tokenCounter;
    }

    /// @notice Is token ke liye approved address (koi na ho to zero address).
    function getApproved(uint256 tokenId) public view returns (address) {
        _requireExists(tokenId);
        return s_tokenApprovals[tokenId];
    }

    /// @notice Kya operator ko owner ke tamam tokens handle karne ki ijazat hai?
    function isApprovedForAll(address owner, address operator) public view returns (bool) {
        return s_operatorApprovals[owner][operator];
    }

    /**
     * @notice ERC165: batao ke ye contract konse interfaces support karta hai.
     * @dev 0x01ffc9a7 = ERC165, 0x80ac58cd = ERC721, 0x5b5e139f = ERC721Metadata.
     *      Marketplaces isi se pehchante hain ke contract NFT hai.
     */
    function supportsInterface(bytes4 interfaceId) external pure returns (bool) {
        return interfaceId == 0x01ffc9a7 || interfaceId == 0x80ac58cd || interfaceId == 0x5b5e139f;
    }

    /*//////////////////////////////////////////////////////////////
                              APPROVALS
    //////////////////////////////////////////////////////////////*/
    /**
     * @notice Ek specific token transfer karne ki ijazat kisi address ko do.
     * @dev Sirf token owner ya us ka operator (approval-for-all wala) ye kar sakta hai.
     */
    function approve(address to, uint256 tokenId) external {
        address owner = ownerOf(tokenId);
        if (to == owner) revert BasicNft__ApproveToCurrentOwner();
        if (msg.sender != owner && !isApprovedForAll(owner, msg.sender)) {
            revert BasicNft__NotOwnerNorApproved(msg.sender, tokenId);
        }
        s_tokenApprovals[tokenId] = to;
        emit Approval(owner, to, tokenId);
    }

    /// @notice Operator ko apne tamam tokens ki ijazat do ya wapas lo.
    function setApprovalForAll(address operator, bool approved) external {
        if (operator == address(0)) revert BasicNft__ZeroAddress();
        s_operatorApprovals[msg.sender][operator] = approved;
        emit ApprovalForAll(msg.sender, operator, approved);
    }

    /*//////////////////////////////////////////////////////////////
                              TRANSFERS
    //////////////////////////////////////////////////////////////*/
    /**
     * @notice Token `from` se `to` ko transfer karo.
     * @dev Caller ya to owner ho, ya approved ho, ya operator ho. Transfer par
     *      purani approval clear ho jati hai (warna purana approved banda
     *      naye owner ka token bhi le sakta tha).
     */
    function transferFrom(address from, address to, uint256 tokenId) public {
        if (to == address(0)) revert BasicNft__ZeroAddress();
        address owner = ownerOf(tokenId);
        if (owner != from) revert BasicNft__TransferFromIncorrectOwner(from, tokenId);
        if (!_isAuthorized(owner, msg.sender, tokenId)) {
            revert BasicNft__NotOwnerNorApproved(msg.sender, tokenId);
        }
        // Effects: approval clear, balances aur owner update.
        s_tokenApprovals[tokenId] = address(0);
        emit Approval(owner, address(0), tokenId);
        s_balances[from] -= 1;
        s_balances[to] += 1;
        s_owners[tokenId] = to;
        emit Transfer(from, to, tokenId);
    }

    /// @notice Safe transfer: agar `to` contract hai to wo NFT receive karna janta ho.
    function safeTransferFrom(address from, address to, uint256 tokenId) external {
        safeTransferFrom(from, to, tokenId, "");
    }

    /// @notice Safe transfer extra data ke saath.
    function safeTransferFrom(address from, address to, uint256 tokenId, bytes memory data) public {
        transferFrom(from, to, tokenId);
        if (!_checkOnERC721Received(from, to, tokenId, data)) {
            revert BasicNft__UnsafeRecipient(to);
        }
    }

    /*//////////////////////////////////////////////////////////////
                          INTERNAL HELPERS
    //////////////////////////////////////////////////////////////*/
    function _requireExists(uint256 tokenId) internal view {
        if (s_owners[tokenId] == address(0)) revert BasicNft__TokenDoesNotExist(tokenId);
    }

    function _isAuthorized(address owner, address spender, uint256 tokenId) internal view returns (bool) {
        return spender == owner || s_tokenApprovals[tokenId] == spender || isApprovedForAll(owner, spender);
    }

    /// @dev Agar recipient contract hai (code size > 0) to us se poochho ke NFT qabool hai.
    function _checkOnERC721Received(address from, address to, uint256 tokenId, bytes memory data)
        internal
        returns (bool)
    {
        if (to.code.length == 0) return true; // EOA hai, hamesha theek.
        try IERC721Receiver(to).onERC721Received(msg.sender, from, tokenId, data) returns (bytes4 retval) {
            return retval == IERC721Receiver.onERC721Received.selector;
        } catch {
            return false;
        }
    }
}
