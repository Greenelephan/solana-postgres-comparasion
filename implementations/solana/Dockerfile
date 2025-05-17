FROM ubuntu:22.04

# Install dependencies
RUN apt-get update && apt-get install -y \
    curl \
    git \
    python3 \
    python3-pip \
    build-essential \
    pkg-config \
    libssl-dev \
    libudev-dev \
    libclang-dev \
    cmake \
    npm

# Install Rust
RUN curl https://sh.rustup.rs -sSf | sh -s -- -y
ENV PATH="/root/.cargo/bin:${PATH}"

# Install Solana CLI
RUN curl -sSfL https://release.solana.com/v1.18.11/install | bash
ENV PATH="/root/.local/share/solana/install/active_release/bin:${PATH}"
RUN ln -s /root/.local/share/solana/install/active_release/bin/solana* /usr/local/bin/

# Set workdir and copy project
WORKDIR /solana
COPY . /solana

# Install Node.js dependencies for client
RUN cd /solana && npm install || true

# Expose Solana validator port
EXPOSE 8899

# Default command: start validator
CMD bash -c "solana-test-validator --ledger /solana/test-ledger --reset" 