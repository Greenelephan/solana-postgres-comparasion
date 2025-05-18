FROM ubuntu:22.04

# Prevent interactive prompts during installation
ENV DEBIAN_FRONTEND=noninteractive

# Install dependencies
RUN apt-get update && apt-get install -y \
    build-essential \
    pkg-config \
    libudev-dev \
    llvm \
    libclang-dev \
    protobuf-compiler \
    libssl-dev \
    curl \
    git \
    nodejs \
    npm \
    python3 \
    && rm -rf /var/lib/apt/lists/*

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

# Install yarn
RUN npm install --global yarn

# Set working directory
WORKDIR /app

# Create local test validator config
RUN mkdir -p /root/.config/solana/cli
RUN echo "---\njson_rpc_url: http://127.0.0.1:8899\nwebsocket_url: ws://127.0.0.1:8900\nkeypath: ~\ncommitment: confirmed" > /root/.config/solana/cli/config.yml

# Default command
CMD ["/bin/bash"]
