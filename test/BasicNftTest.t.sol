// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BasicNft} from "../src/BasicNft.sol";

/// @notice Minimal cheatcode interface (forge-std nahi use kar rahe).
interface Vm {
    function prank(address) external;
    function startPrank(address) external;
    function stopPrank() external;
    function deal(address, uint256) external;
    function expectRevert(bytes4) external;
    function expectRevert(bytes calldata) external;
    function warp(uint256) external;
    function sign(uint256, bytes32) external returns (uint8, bytes32, bytes32);
    function addr(uint256) external returns (address);
}

/// @notice Acha receiver contract jo safeTransfer qabool karta hai.
contract GoodReceiver {
    function onERC721Received(address, address, uint256, bytes calldata) external pure returns (bytes4) {
        return bytes4(keccak256("onERC721Received(address,address,uint256,bytes)"));
    }
}

/// @notice Bura receiver: NFT qabool nahi karta, safeTransfer revert hona chahiye.
contract BadReceiver {}

contract BasicNftTest {
    Vm internal vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    BasicNft internal nft;
    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);
    address internal carol = address(0xCA401);

    string internal constant URI_0 = "ipfs://saylani/0.json";

    function setUp() public {
        nft = new BasicNft("Saylani NFT", "SNFT");
    }

    /* ------------------------- assertion helpers ------------------------- */
    function assertEq(address a, address b, string memory msg_) internal pure {
        require(a == b, msg_);
    }

    function assertEq(uint256 a, uint256 b, string memory msg_) internal pure {
        require(a == b, msg_);
    }

    function assertEq(string memory a, string memory b, string memory msg_) internal pure {
        require(keccak256(bytes(a)) == keccak256(bytes(b)), msg_);
    }

    function assertTrue(bool cond, string memory msg_) internal pure {
        require(cond, msg_);
    }

    /* ------------------------------- tests ------------------------------- */

    function testMintSetsOwnerBalanceAndUri() public {
        uint256 tokenId = nft.mint(alice, URI_0);
        assertEq(tokenId, 0, "pehla token id 0 hona chahiye");
        assertEq(nft.ownerOf(0), alice, "owner alice honi chahiye");
        assertEq(nft.balanceOf(alice), 1, "balance 1 hona chahiye");
        assertEq(nft.tokenURI(0), URI_0, "uri match nahi");
        assertEq(nft.totalSupply(), 1, "supply 1 honi chahiye");
        assertEq(nft.name(), "Saylani NFT", "name ghalat");
        assertEq(nft.symbol(), "SNFT", "symbol ghalat");
    }

    function testMintIncrementsTokenIds() public {
        nft.mint(alice, URI_0);
        uint256 second = nft.mint(bob, "ipfs://saylani/1.json");
        assertEq(second, 1, "dusra token id 1 hona chahiye");
        assertEq(nft.ownerOf(1), bob, "dusre ka owner bob");
        assertEq(nft.balanceOf(alice), 1, "alice balance");
        assertEq(nft.balanceOf(bob), 1, "bob balance");
    }

    function testMintToZeroAddressReverts() public {
        vm.expectRevert(BasicNft.BasicNft__ZeroAddress.selector);
        nft.mint(address(0), URI_0);
    }

    function testOwnerOfNonexistentReverts() public {
        vm.expectRevert(abi.encodeWithSelector(BasicNft.BasicNft__TokenDoesNotExist.selector, 999));
        nft.ownerOf(999);
    }

    function testTransferFromByOwner() public {
        nft.mint(alice, URI_0);
        vm.prank(alice);
        nft.transferFrom(alice, bob, 0);
        assertEq(nft.ownerOf(0), bob, "owner bob hona chahiye");
        assertEq(nft.balanceOf(alice), 0, "alice balance 0");
        assertEq(nft.balanceOf(bob), 1, "bob balance 1");
    }

    function testTransferFromUnauthorizedReverts() public {
        nft.mint(alice, URI_0);
        vm.prank(carol); // carol na owner hai na approved
        vm.expectRevert(abi.encodeWithSelector(BasicNft.BasicNft__NotOwnerNorApproved.selector, carol, 0));
        nft.transferFrom(alice, carol, 0);
    }

    function testApproveAndTransferByApproved() public {
        nft.mint(alice, URI_0);
        vm.prank(alice);
        nft.approve(bob, 0);
        assertEq(nft.getApproved(0), bob, "approved bob hona chahiye");

        vm.prank(bob);
        nft.transferFrom(alice, carol, 0);
        assertEq(nft.ownerOf(0), carol, "owner carol honi chahiye");
        // Transfer ke baad approval clear ho jani chahiye.
        assertEq(nft.getApproved(0), address(0), "approval clear nahi hui");
    }

    function testApproveByNonOwnerReverts() public {
        nft.mint(alice, URI_0);
        vm.prank(carol);
        vm.expectRevert(abi.encodeWithSelector(BasicNft.BasicNft__NotOwnerNorApproved.selector, carol, 0));
        nft.approve(carol, 0);
    }

    function testSetApprovalForAllOperatorCanTransfer() public {
        nft.mint(alice, URI_0);
        nft.mint(alice, "ipfs://saylani/1.json");
        vm.prank(alice);
        nft.setApprovalForAll(bob, true);
        assertTrue(nft.isApprovedForAll(alice, bob), "operator approved hona chahiye");

        vm.prank(bob);
        nft.transferFrom(alice, carol, 1);
        assertEq(nft.ownerOf(1), carol, "operator transfer fail");

        // Ijazat wapas lene ke baad operator transfer nahi kar sakta.
        vm.prank(alice);
        nft.setApprovalForAll(bob, false);
        vm.prank(bob);
        vm.expectRevert(abi.encodeWithSelector(BasicNft.BasicNft__NotOwnerNorApproved.selector, bob, 0));
        nft.transferFrom(alice, carol, 0);
    }

    function testSafeTransferToGoodReceiver() public {
        GoodReceiver receiver = new GoodReceiver();
        nft.mint(alice, URI_0);
        vm.prank(alice);
        nft.safeTransferFrom(alice, address(receiver), 0);
        assertEq(nft.ownerOf(0), address(receiver), "receiver owner hona chahiye");
    }

    function testSafeTransferToBadReceiverReverts() public {
        BadReceiver receiver = new BadReceiver();
        nft.mint(alice, URI_0);
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(BasicNft.BasicNft__UnsafeRecipient.selector, address(receiver)));
        nft.safeTransferFrom(alice, address(receiver), 0);
        // Revert ki wajah se owner ab bhi alice hai.
        assertEq(nft.ownerOf(0), alice, "owner alice hi rehni chahiye");
    }

    function testSupportsInterface() public view {
        assertTrue(nft.supportsInterface(0x01ffc9a7), "ERC165 support hona chahiye");
        assertTrue(nft.supportsInterface(0x80ac58cd), "ERC721 support hona chahiye");
        assertTrue(nft.supportsInterface(0x5b5e139f), "Metadata support hona chahiye");
        require(!nft.supportsInterface(0xdeadbeef), "random interface support nahi hona chahiye");
    }

    function testBalanceOfZeroAddressReverts() public {
        vm.expectRevert(BasicNft.BasicNft__ZeroAddress.selector);
        nft.balanceOf(address(0));
    }
}
