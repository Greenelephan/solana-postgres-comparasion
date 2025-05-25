FROM ubuntu:22.04

# Prevent interactive prompts during installation
ENV DEBIAN_FRONTEND=noninteractive

# Install system dependencies
RUN apt-get update && apt-get install -y \
    curl \
    build-essential \
    pkg-config \
    libudev-dev \
    llvm \
    libclang-dev \
    protobuf-compiler \
    libssl-dev \
    && rm -rf /var/lib/apt/lists/*

# Install Node.js 20
RUN curl -fsSL https://deb.nodesource.com/setup_20.x | bash - && \
    apt-get install -y nodejs && \
    rm -rf /var/lib/apt/lists/*

# Install Rust
ENV RUST_VERSION=1.75.0
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain $RUST_VERSION
ENV PATH="/root/.cargo/bin:${PATH}"

# Install Solana CLI
ENV SOLANA_VERSION=1.18.26
RUN sh -c "$(curl -sSfL https://release.anza.xyz/v${SOLANA_VERSION}/install)" && \
    mkdir -p /usr/local/bin/ && \
    mv /root/.local/share/solana/install/active_release/bin/* /usr/local/bin/
ENV PATH="/usr/local/bin:${PATH}"

WORKDIR /app

# Copy package files and install dependencies
COPY package*.json ./
RUN npm ci

# Copy project files
COPY . .

# Generate keypair for development
RUN solana-keygen new --no-bip39-passphrase -o /root/.config/solana/id.json --silent || true

# Build the Solana program
RUN cargo build-sbf || true

EXPOSE 8899 8900

# Start validator and keep container running
CMD ["bash", "-c", "solana-test-validator --quiet --reset & sleep 5 && tail -f /dev/null"]
