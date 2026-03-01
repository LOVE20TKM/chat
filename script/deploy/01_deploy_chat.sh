#!/bin/bash

# Ensure environment is initialized
if [ -z "$RPC_URL" ]; then
    echo -e "\033[31mError:\033[0m Environment not initialized. Please run 00_init.sh first."
    return 1
fi

echo "Deploying LOVE20Chat contract..."

forge_script ../DeployLOVE20Chat.s.sol:DeployLOVE20Chat --sig "run()"

if [ $? -eq 0 ]; then
    # Load deployed address
    source $network_dir/address.chat.params
    echo -e "\033[32m✓\033[0m LOVE20Chat deployed at: $chatAddress"
    return 0
else
    echo -e "\033[31m✗\033[0m Failed to deploy LOVE20Chat"
    return 1
fi
