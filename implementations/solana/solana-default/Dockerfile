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

# Install Node.js 20 (latest LTS)
RUN curl -fsSL https://deb.nodesource.com/setup_20.x | bash - && \
    apt-get install -y nodejs && \
    rm -rf /var/lib/apt/lists/*

# Install latest stable Rust
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain stable
ENV PATH="/root/.cargo/bin:${PATH}"

# Update Rust to latest and add required components
RUN rustup update && \
    rustup component add rust-src

# Install latest Solana CLI
RUN sh -c "$(curl -sSfL https://release.anza.xyz/stable/install)" && \
    mkdir -p /usr/local/bin/ && \
    mv /root/.local/share/solana/install/active_release/bin/* /usr/local/bin/
ENV PATH="/usr/local/bin:${PATH}"

WORKDIR /app

# Copy package files and install dependencies
COPY package*.json ./
RUN npm install

# Copy project files
COPY . .

# Generate keypair for development
RUN solana-keygen new --no-bip39-passphrase -o /root/.config/solana/id.json --silent || true

# Build the Solana program
RUN cargo build-sbf || true

EXPOSE 8899 8900

# Start validator and keep container running
CMD ["bash", "-c", "solana-test-validator --quiet --reset & sleep 5 && tail -f /dev/null"]
