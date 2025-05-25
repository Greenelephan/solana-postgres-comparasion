# Solana Default Implementation - Digital Certification

Part of thesis: **Empirische Evaluation von Solana-Smart-Contracts gegenüber PostgreSQL**

## Setup & Testing (Docker - for thesis comparison)

```bash
# Start container
docker-compose up -d

# Deploy program and run tests with thesis metrics
docker-compose exec solana-default bash cicd.sh
docker-compose exec solana-default npm run test:metrics

# Stop container
docker-compose down
```

## Setup & Testing (Local - for development)

```bash
# Start local validator (terminal 1)
solana-test-validator

# Deploy and test (terminal 2)
./cicd.sh
npm run test:metrics
```

## What This Tests

- **Security**: Access control, immutability
- **Performance**: Concurrent operations, throughput, latency  
- **Cost**: Transaction fees, storage costs
- **Query Performance**: Account fetching, batch operations

## Output

- **Console logs**: Real-time test results
- **JSON file**: `solana_default_test_results_[timestamp].json` for thesis comparison



## Implementation Details

- **Type**: Basic Solana program (default version)
- **Security**: Signature-based access control
- **Storage**: Account rent model
- **Concurrency**: Parallel transaction processing
- **Queries**: Client-side filtering of account data
