#!/bin/bash

echo "========================================="
echo "Verifying Chat Configuration"
echo "========================================="

# Ensure environment is initialized
if [ -z "$chatAddress" ]; then
    echo -e "\033[31mError:\033[0m Chat address not set"
    return 1
fi

# Validate initialization parameters are set
echo "Validating initialization parameters..."
missing_params=0

if [ -z "$LOVE20_TOKEN_ADDRESS" ]; then
    echo -e "\033[31m✗\033[0m LOVE20_TOKEN_ADDRESS not set"
    ((missing_params++))
fi

if [ -z "$ORIGIN_BLOCKS" ]; then
    echo -e "\033[31m✗\033[0m ORIGIN_BLOCKS not set"
    ((missing_params++))
fi

if [ -z "$PHASE_BLOCKS" ]; then
    echo -e "\033[31m✗\033[0m PHASE_BLOCKS not set"
    ((missing_params++))
fi

if [ $missing_params -gt 0 ]; then
    echo -e "\033[31mError:\033[0m $missing_params initialization parameter(s) missing"
    echo "Please ensure all parameters are loaded from chat.params"
    return 1
fi

echo -e "\033[32m✓\033[0m All initialization parameters are set"
echo ""

echo -e "Chat Address: $chatAddress\n"

# Track failures
failed_checks=0

# Verify initialization parameters match contract values
echo "Verifying initialization parameters match contract values..."

# Check LOVE20_TOKEN_ADDRESS
check_equal "Chat: LOVE20_TOKEN_ADDRESS" $LOVE20_TOKEN_ADDRESS $(cast_call $chatAddress "LOVE20_TOKEN_ADDRESS()(address)")
[ $? -ne 0 ] && ((failed_checks++))
echo ""

# Check ORIGIN_BLOCKS (originBlocks is in Phase contract)
check_equal "Chat: ORIGIN_BLOCKS" $ORIGIN_BLOCKS $(cast_call $chatAddress "originBlocks()(uint256)")
[ $? -ne 0 ] && ((failed_checks++))
echo ""

# Check PHASE_BLOCKS
check_equal "Chat: PHASE_BLOCKS" $PHASE_BLOCKS $(cast_call $chatAddress "phaseBlocks()(uint256)")
[ $? -ne 0 ] && ((failed_checks++))
echo ""

# Check MAX_MESSAGE_SIZE
actual_max_size=$(cast_call $chatAddress "MAX_MESSAGE_SIZE()(uint256)")
echo -e "\033[32m✓\033[0m Chat: MAX_MESSAGE_SIZE"
echo -e "  Actual: $actual_max_size"
echo ""

# Check BURN_BPS
actual_burn_bps=$(cast_call $chatAddress "BURN_BPS()(uint256)")
echo -e "\033[32m✓\033[0m Chat: BURN_BPS"
echo -e "  Actual: $actual_burn_bps"
echo ""

# Summary
echo "========================================="
if [ $failed_checks -eq 0 ]; then
    echo -e "\033[32m✓ All parameter checks passed (3/3)\033[0m"
    echo "========================================="
    return 0
else
    echo -e "\033[31m✗ $failed_checks check(s) failed\033[0m"
    echo "========================================="
    return 1
fi
