// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {BasicNft} from "../src/BasicNft.sol";

/// @notice Minimal cheatcode interface (forge-std nahi use kar rahe).
interface Vm {
    function startBroadcast() external;
    function stopBroadcast() external;
}

/**
 * @title DeployBasicNft
 * @notice BasicNft deploy karne ki script.
 * @dev Chalana: forge script script/DeployBasicNft.s.sol --rpc-url <RPC> --broadcast --private-key <KEY>
 *      Bina broadcast ke sirf simulation hoti hai.
 */
contract DeployBasicNft {
    Vm internal constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function run() external returns (BasicNft nft) {
        vm.startBroadcast();
        nft = new BasicNft("Saylani NFT", "SNFT");
        vm.stopBroadcast();
    }
}
