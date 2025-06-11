#!/bin/bash

# This script is for quick building & deploying of the program.
# It also serves as a reference for the commands used for building & deploying Solana programs.
# Run this bad boy with "bash cicd.sh" or "./cicd.sh"

# Create program keypair if it doesn't exist
if [ ! -f "program-keypair.json" ]; then
    echo "Generating new program keypair..."
    solana-keygen new --no-bip39-passphrase -o program-keypair.json
fi

echo "Building Solana program..."
cargo build-sbf --manifest-path=./Cargo.toml
echo "Setting Solana config to use localhost..."
solana config set --url http://127.0.0.1:8899
solana program deploy ./target/sbf-solana-solana/release/solana_security_enhanced.so --program-id program-keypair.json
