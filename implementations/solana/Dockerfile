FROM ubuntu:22.04

RUN apt-get update && apt-get install -y \
    curl \
    build-essential \
    git \
    pkg-config \
    libudev-dev \
    libssl-dev \
    nodejs \
    npm

RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
ENV PATH="/root/.cargo/bin:${PATH}"

RUN sh -c "$(curl -sSfL https://release.anza.xyz/v2.2.6/install)"
ENV PATH="/root/.local/share/solana/install/active_release/bin:${PATH}"

RUN npm install -g @coral-xyz/anchor-cli

WORKDIR /app
COPY . .

# Build the program
RUN cd solana-cert && anchor build

# Entry point
CMD ["/bin/bash", "-c", "cd solana-cert && anchor test"]
