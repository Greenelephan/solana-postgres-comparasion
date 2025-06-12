# Solana Digital Certification Implementation

This directory contains two Solana blockchain implementations of a digital certification system for comparison testing:

- **solana-default**: Basic smart contract implementation
- **solana-security-enhanced**: Advanced implementation with enhanced security features

## Architecture Overview

### Default Implementation
- Basic certificate storage on blockchain
- Signature-based access control
- Standard account rent model
- Direct instruction processing

### Security-Enhanced Implementation
- Role-based access control with authority management
- Enhanced validation and state management
- Comprehensive logging with revocation timestamps
- Additional security metadata and versioning

## Prerequisites

- Docker & Docker Compose
- Node.js 16+ (for local development)
- Solana CLI tools (included in Docker containers)

## Quick Setup & Testing

### Using Docker (Recommended)

#### Default Implementation

```bash
cd solana-default

# Start container with Solana validator
docker-compose up -d

# Deploy program and run tests
docker-compose exec solana-default bash cicd.sh
docker-compose exec solana-default bash -c "cd client && npm run test"

# View results
docker-compose exec solana-default cat solana_default_test_results_*.json

# Cleanup
docker-compose down
```

#### Security-Enhanced Implementation

```bash
cd solana-security-enhanced

# Start container with Solana validator
docker-compose up -d

# Deploy program and run tests
docker-compose exec solana-enhanced bash cicd.sh
docker-compose exec solana-enhanced bash -c "cd client && npm run test"

# View results  
docker-compose exec solana-enhanced cat solana_enhanced_test_results_*.json

# Cleanup
docker-compose down
```

### Local Development Setup

If you prefer to run locally instead of using Docker:

#### Prerequisites
```bash
# Install Solana CLI
sh -c "$(curl -sSfL https://release.solana.com/stable/install)"

# Install Node.js dependencies
cd solana-default  # or solana-security-enhanced
npm install
```

#### Running Locally

```bash
# Terminal 1: Start local validator
solana-test-validator

# Terminal 2: Deploy and test (in implementation directory)
./cicd.sh
cd client
npm run test
```

## Understanding the Build Process

### CICD Script (`cicd.sh`)

The build script performs these steps:
1. **Generate Program Keypair**: Creates unique program ID if needed
2. **Build Program**: Compiles Rust smart contract to BPF bytecode
3. **Configure Solana**: Sets cluster to localhost
4. **Deploy Program**: Uploads compiled program to blockchain

### Program Structure

Both implementations follow standard Solana program architecture:
- `src/lib.rs`: Main program entry point
- `src/instructions/`: Instruction handlers
- `client/`: TypeScript client for testing
- `Cargo.toml`: Rust dependencies

## Test Results & Metrics

### Output Files

- **Default**: `solana_default_test_results_[timestamp].json`
- **Enhanced**: `solana_enhanced_test_results_[timestamp].json`

### Measured Metrics

#### Security Metrics
- **Access Control**: Authority validation and unauthorized access prevention
- **Immutability**: Data tampering prevention and certificate modification blocking
- **Audit Trail**: Transaction history and comprehensive logging

#### Performance Metrics
- **Concurrent Processing**: Parallel transaction handling
- **Throughput**: Operations per second
- **Latency**: Average, median, and 95th percentile response times

#### Cost Metrics
- **Transaction Fees**: Average fees in lamports and SOL
- **Storage Costs**: Account rent and storage requirements
- **Monthly Estimates**: Projected operational costs

#### Query Performance
- **Account Fetching**: Individual account retrieval speed
- **Batch Operations**: Multiple account access performance
- **Filtering**: Client-side data processing capabilities

## Understanding Test Results

### Security Metrics

The tests evaluate:
- **Access Control**: Authority validation and prevention of unauthorized operations
- **Immutability**: Protection against certificate data tampering and unauthorized modifications
- **Audit Trail**: Transaction history completeness and blockchain-based logging

### Performance Metrics

Key measurements:
- **Throughput**: Operations processed per second under concurrent load
- **Latency**: Response times (average, median, and 95th percentile)
- **Concurrent Processing**: Performance with multiple simultaneous transactions
- **Transaction Confirmation**: Blockchain finality and confirmation times

### Cost Analysis

- **Transaction Fees**: Per-operation costs in lamports and SOL
- **Storage Costs**: Account rent requirements and data storage fees
- **Monthly Estimates**: Projected operational costs based on usage patterns
- **Network Fees**: Blockchain transaction processing costs

### Query Performance

- **Account Access**: Speed of individual certificate retrieval
- **Batch Retrieval**: Performance when accessing multiple certificates
- **Client-side Processing**: Data filtering and processing capabilities
- **Network Latency**: RPC call response times

## Troubleshooting

### Common Issues

#### Docker Issues
```bash
# Check container status
docker-compose ps

# View container logs
docker-compose logs

# Restart if needed
docker-compose restart
```

#### Build Issues
```bash
# Inside container or locally
cargo clean
cargo build-sbf

# Check Solana configuration
solana config get
```

#### Deployment Issues
```bash
# Check validator is running
solana cluster-version

# Check account balance
solana balance

# Verify program deployment
solana program show <program-id>
```

### Debugging Tests

```bash
# Run tests with verbose output (from client directory)
cd client
npm run test -- --verbose

# Check program logs
solana logs <program-id>
```

## Development Notes

### Program IDs
Each deployment generates a unique program keypair stored in `program-keypair.json`. This ensures isolated testing environments.

### Client Configuration
The TypeScript client automatically configures for:
- Local development: `http://127.0.0.1:8899`
- Docker environment: Container networking

### Testing Strategy
Tests include:
1. **Functional Testing**: Basic operations (create, verify, revoke)
2. **Security Testing**: Access control and unauthorized operations
3. **Performance Testing**: Concurrent operations and throughput
4. **Cost Analysis**: Fee calculation and storage costs


## Cleanup

```bash
# Stop containers
docker-compose down

# Remove test data and accounts
rm -rf test-ledger/
rm program-keypair.json

# Full cleanup including images
docker-compose down --rmi all
```

## Key Files

- `cicd.sh`: Build and deployment script
- `src/lib.rs`: Main program logic
- `client/test.ts`: Test suite and metrics collection
- `docker-compose.yml`: Container configuration
- `package.json`: Node.js dependencies and scripts
