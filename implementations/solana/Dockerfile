FROM ubuntu:22.04

# Prevent interactive prompts during installation
ENV DEBIAN_FRONTEND=noninteractive

# Install dependencies
RUN apt-get update && apt-get install -y \
    curl \
    gnupg \
    ca-certificates \
    build-essential \
    pkg-config \
    libudev-dev \
    llvm \
    libclang-dev \
    protobuf-compiler \
    libssl-dev \
    git \
    python3 \
    && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL https://deb.nodesource.com/setup_22.x | bash - && \
    apt-get install -y nodejs && \
    npm install -g npm@latest && \
    rm -rf /var/lib/apt/lists/*
# Install Rust
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
ENV PATH="/root/.cargo/bin:${PATH}"
RUN rustup component add rustfmt clippy

# Install Solana CLI
RUN sh -c "$(curl -sSfL https://release.anza.xyz/stable/install)" && \
    mkdir -p /usr/local/bin/ && \
    mv /root/.local/share/solana/install/active_release/bin/* /usr/local/bin/

# Add Solana to PATH
ENV PATH="/usr/local/bin:${PATH}"
# Install only essential global tools
RUN npm install -g yarn
# Set working directory
WORKDIR /app
# Create directories for Solana config
RUN mkdir -p /root/.config/solana/cli
# Generate keypair (without passphrase)
RUN mkdir -p /root/.config/solana
RUN solana-keygen new --no-bip39-passphrase -o /root/.config/solana/id.json --silent
# Set configuration to use local validator
RUN echo "---\njson_rpc_url: http://127.0.0.1:8899\nwebsocket_url: ws://127.0.0.1:8900\nkeypath: /root/.config/solana/id.json\ncommitment: confirmed" > /root/.config/solana/cli/config.yml
# Create reset validator script
RUN echo '#!/bin/bash\npkill solana-test-validator\nsleep 2\nsolana-test-validator --quiet &\necho "Validator reset"' > /app/reset_validator.sh && \
    chmod +x /app/reset_validator.sh
# Default command
CMD ["/bin/bash"]
