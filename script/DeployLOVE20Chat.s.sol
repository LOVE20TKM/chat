// SPDX-License-Identifier: MIT
pragma solidity =0.8.17;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {LOVE20Chat} from "../src/LOVE20Chat.sol";

/**
 * @title DeployLOVE20Chat
 * @notice Deployment script for the LOVE20Chat contract
 */
contract DeployLOVE20Chat is Script {
    function run() external {
        address love20TokenAddress = vm.envAddress("LOVE20_TOKEN_ADDRESS");

        // Load Chat parameters from environment (with defaults)
        uint256 originBlocks = vm.envOr("ORIGIN_BLOCKS", uint256(0));
        uint256 phaseBlocks = vm.envOr("PHASE_BLOCKS", uint256(172800)); // ~1 week at 2s/block

        console2.log("=== Deployment Parameters ===");
        console2.log("LOVE20 Token Address:", love20TokenAddress);
        console2.log("Origin Blocks:", originBlocks);
        console2.log("Phase Blocks:", phaseBlocks);

        // Use keystore account (configured via --account flag)
        vm.startBroadcast();

        // Deploy LOVE20Chat contract with all parameters
        LOVE20Chat chat = new LOVE20Chat(
            love20TokenAddress,
            originBlocks,
            phaseBlocks
        );

        console2.log("LOVE20Chat deployed at:", address(chat));

        vm.stopBroadcast();

        // Save the deployed address to params file
        string memory network = vm.envOr("network", string("anvil"));
        string memory addressFile = string.concat(
            "script/network/",
            network,
            "/address.chat.params"
        );

        string memory content = string.concat(
            "chatAddress=",
            vm.toString(address(chat)),
            "\n"
        );

        vm.writeFile(addressFile, content);
        console2.log("Address saved to:", addressFile);

        console2.log("\n=== Deployment Summary ===");
        console2.log("LOVE20Chat Address:", address(chat));
        console2.log("Network:", network);
        console2.log("\nConfiguration:");
        console2.log("  - LOVE20 Token:", love20TokenAddress);
        console2.log("  - Origin Blocks:", originBlocks);
        console2.log("  - Phase Blocks:", phaseBlocks);
    }
}
