FROM ubuntu:22.04

# Prevent interactive prompts during package installation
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
    wget \
    tar \
    unzip \
    ca-certificates \
    python3 \
    nodejs \
    npm

# Install Rust
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
ENV PATH="/root/.cargo/bin:${PATH}"

# Add Solana BPF tools to cargo
RUN rustup component add rustfmt && \
    rustup target add wasm32-unknown-unknown && \
    rustup target add wasm32-wasip1 && \
    rustup default stable

# Install Solana CLI
RUN sh -c "$(curl -sSfL https://release.solana.com/v2.1.21/install)" && \
    echo 'export PATH="$HOME/.local/share/solana/install/active_release/bin:$PATH"' >> ~/.bashrc

ENV PATH="/root/.local/share/solana/install/active_release/bin:${PATH}"

# Set working directory
WORKDIR /app

# Copy project files
COPY Cargo.toml Cargo.lock ./
COPY src/ ./src/
COPY package.json package-lock.json tsconfig.json ./
COPY client/ ./client/
COPY program-keypair.json ./
COPY cicd.sh ./

# Make script executable
RUN chmod +x cicd.sh

# Install Node.js dependencies
RUN npm ci

# Create and configure the test ledger directory
RUN mkdir -p test-ledger

# Default command: run Solana test validator and deploy program
CMD solana-test-validator --reset --quiet & \
    sleep 5 && \
    ./cicd.sh && \
    echo "Solana program deployed. Running in test mode..." && \
    tail -f /dev/null
