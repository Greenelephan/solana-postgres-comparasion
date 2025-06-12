# Digital Certification System Comparison

This project compares two different approaches for implementing a digital certification system: **Solana blockchain smart contracts** vs **PostgreSQL database**. Each technology has been implemented in both **default** and **security-enhanced** versions to measure the impact of additional security features.

## Project Goal

The main goal is to evaluate and compare how different technologies and implementation approaches affect:

- **Security**: Access control, data immutability, audit capabilities
- **Performance**: Throughput, latency, concurrent processing
- **Cost**: Storage requirements, transaction fees, operational costs
- **Query Performance**: Data retrieval speed, complex operations

## Project Structure

```
implementations/
├── postgres/                    # PostgreSQL implementations
│   ├── postgres-default/        # Basic PostgreSQL version
│   └── postgres-security-enhanced/  # Enhanced security PostgreSQL version
└── solana/                      # Solana blockchain implementations
    ├── solana-default/          # Basic Solana smart contract
    └── solana-security-enhanced/ # Enhanced security Solana smart contract
```

## Quick Start

### Prerequisites

- Docker & Docker Compose v28.1+
- Python v3.7+
- Node.js v23.11 (for Solana implementations)

### Running PostgreSQL Tests

```bash
cd implementations/postgres
./setup_complete_testing.sh       # One-time setup

# Test individual implementations
cd postgres-default && python3 test_postgres_default.py
cd ../postgres-security-enhanced && python3 test_postgres_certificates.py
```

### Running Solana Tests

```bash
# Default implementation
cd implementations/solana/solana-default
docker-compose up -d
docker-compose exec solana-default bash cicd.sh
docker-compose exec solana-default npm run test

# Security-enhanced implementation  
cd implementations/solana/solana-security-enhanced
docker-compose up -d
docker-compose exec solana-enhanced bash cicd.sh
docker-compose exec solana-enhanced npm run test
```

## Understanding the Results

### Test Output Files

Results are saved as JSON files with timestamps:

- **PostgreSQL Default**: `postgres_default_test_results_YYYYMMDD_HHMMSS.json` (in postgres-default directory)
- **PostgreSQL Enhanced**: `postgres_security_enhanced_test_results_YYYYMMDD_HHMMSS.json` (in postgres-security-enhanced directory)
- **Solana Default**: `solana_default_test_results_[timestamp].json` (in solana-default directory)
- **Solana Enhanced**: `solana_enhanced_test_results_[timestamp].json` (in solana-security-enhanced directory)

### Metrics Explained

#### Security Metrics

| Metric | Description | What It Measures |
|--------|-------------|------------------|
| `access_control.unauthorized_access_blocked` | Whether unauthorized operations are prevented | System's ability to enforce permissions |
| `audit_trail.log_entries_count` | Number of logged operations | Completeness of audit trail |
| `immutability.data_tamper_prevention` | Protection against data modification | Data integrity mechanisms |

#### Performance Metrics

| Metric | Description | Unit |
|--------|-------------|------|
| `throughput_ops_per_second` | Operations processed per second | ops/sec |
| `average_latency_ms` | Average response time | milliseconds |
| `concurrent_processing.total_operations` | Total operations in test | count |
| `p95_latency_ms` | 95th percentile latency | milliseconds |

#### Cost Metrics

| Metric | Description | PostgreSQL | Solana |
|--------|-------------|------------|--------|
| Storage costs | Data storage requirements | Database size (KB/MB) | Account rent (SOL) |
| Transaction costs | Per-operation costs | Compute resources | Transaction fees (lamports) |
| Operational costs | Monthly estimated costs | Server costs | Network fees |

#### Query Performance Metrics

| Metric | Description | Unit |
|--------|-------------|------|
| `simple_read_avg_ms` | Basic data retrieval speed | milliseconds |
| `complex_query_avg_ms` | Join/aggregation query speed | milliseconds |
| `account_fetch_avg_ms` | Individual record access | milliseconds |
| `batch_fetch_avg_ms` | Multiple record access | milliseconds |

## Implementation Differences

### Default vs Security-Enhanced

**Default Implementations:**
- Basic access control
- Standard data validation
- Simple audit logging
- Minimal security overhead

**Security-Enhanced Implementations:**
- Role-based access control
- Hash chain integrity verification
- Comprehensive audit trails
- Additional security validations

### PostgreSQL vs Solana

**PostgreSQL Approach:**
- Traditional relational database
- SQL-based operations
- ACID transactions
- Server-side processing

**Solana Approach:**
- Blockchain-based smart contracts
- Account-based data model
- Parallel transaction processing
- Client-side querying

