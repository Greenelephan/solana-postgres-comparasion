# PostgreSQL Digital Certification Implementation

This directory contains two PostgreSQL implementations of a digital certification system for comparison testing:

- **postgres-default**: Basic implementation with standard features
- **postgres-security-enhanced**: Advanced implementation with additional security features

## Architecture Overview

### Default Implementation
- Basic certificate storage and retrieval
- Simple user role management
- Standard audit logging
- Direct database operations

### Security-Enhanced Implementation  
- Enhanced access control with role validation
- Hash chain integrity verification
- Comprehensive audit trails
- Advanced security functions

## Quick Setup & Testing

### Automated Setup (Recommended)

```bash
# Complete setup and testing in one command
./setup_complete_testing.sh
```

This script will:
1. Start both PostgreSQL containers
2. Load database schemas and functions
3. Create test users
4. Run the comprehensive test framework

### Manual Setup

#### 1. Start Database Containers

```bash
# Start default implementation
cd postgres-default
docker-compose up -d

# Start security-enhanced implementation
cd ../postgres-security-enhanced  
docker-compose up -d
```

#### 2. Load Database Functions

```bash
# Load default implementation functions
docker exec -i postgres-default-postgres-1 psql -U certadmin -d certificates_default < postgres-default/functions/functions.sql

# Load security-enhanced functions
docker exec -i postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates < postgres-security-enhanced/functions/functions.sql
docker exec -i postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates < postgres-security-enhanced/functions/hash-chain.sql
```

#### 3. Create Test Users

```bash
# Default implementation users
docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "
INSERT INTO certificate_default.users (name, role) 
VALUES ('Test Issuer', 'issuer'), ('Test Recipient', 'verifier'), ('Test Admin', 'admin') 
ON CONFLICT DO NOTHING;"

# Security-enhanced implementation users
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "
CREATE EXTENSION IF NOT EXISTS pgcrypto;
INSERT INTO certificate_system.users (name, public_key, role) 
VALUES ('Test Issuer', 'pk_issuer_123', 'issuer'), ('Test Recipient', 'pk_recipient_456', 'verifier'), ('Test Admin', 'pk_admin_789', 'admin') 
ON CONFLICT (public_key) DO NOTHING;"
```

## Running Tests

### Individual Implementation Tests (Recommended)

```bash
# Test default implementation
cd postgres-default
python3 test_postgres_default.py

# Test security-enhanced implementation
cd postgres-security-enhanced
python3 test_postgres_certificates.py
```

**Output Files**: 
- `postgres_default_test_results_YYYYMMDD_HHMMSS.json` (in postgres-default directory)
- `postgres_security_enhanced_test_results_YYYYMMDD_HHMMSS.json` (in postgres-security-enhanced directory)

Each test measures:
- Security model evaluation
- Performance under concurrent load
- Storage and cost analysis
- Query performance metrics

### Comparing Results

To compare implementations, simply review the generated JSON files:

```bash
# View default implementation results
cat postgres-default/postgres_default_test_results_*.json

# View security-enhanced implementation results  
cat postgres-security-enhanced/postgres_security_enhanced_test_results_*.json
```

Both files contain the same metric categories (security, performance, cost, query_performance) for easy comparison.

### Quick Verification Test

```bash
# Quick health check of both implementations
./test_both_postgres.sh
```

## Database Configuration

### Connection Details

| Implementation | Port | Database | Schema |
|---------------|------|----------|---------|
| Default | 5433 | certificates_default | certificate_default |
| Security-Enhanced | 5432 | certificates | certificate_system |

### Performance Tuning

Both containers are configured with:
- `max_connections=1000`
- `shared_buffers=2GB`
- `work_mem=64MB`
- `effective_cache_size=6GB`

## Understanding Test Results

### Security Metrics

The tests evaluate:
- **Access Control**: Unauthorized operation prevention
- **Audit Trail**: Log completeness and integrity
- **Data Integrity**: Hash chain verification (enhanced version only)

### Performance Metrics

Key measurements:
- **Throughput**: Operations per second under load
- **Latency**: Average, median, and 95th percentile response times
- **Concurrency**: Performance with multiple simultaneous operations

### Cost Analysis

- **Storage Costs**: Database size and table sizes
- **Operational Costs**: Estimated monthly server costs
- **Resource Usage**: Memory and CPU utilization patterns

## Troubleshooting

### Check Container Status

```bash
# Verify containers are running
docker-compose ps

# Check logs if issues occur
docker-compose logs postgres
```

### Verify Database Connectivity

```bash
# Test default implementation
docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "SELECT 1;"

# Test security-enhanced implementation  
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "SELECT 1;"
```

### Verify Functions Loaded

```bash
# Check default functions
docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "\df certificate_default.*"

# Check enhanced functions
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "\df certificate_system.*"
```

### Common Issues

1. **Port conflicts**: Make sure ports 5432 and 5433 are available
2. **Memory issues**: Adjust Docker memory limits if containers fail to start
3. **Permission errors**: Ensure Docker has sufficient permissions
4. **Function loading errors**: Check that SQL files exist and are accessible

## Cleanup

```bash
# Stop and remove containers
cd postgres-default && docker-compose down
cd ../postgres-security-enhanced && docker-compose down

# Remove volumes (optional - this deletes all data)
docker volume prune
```

## Key Files

- `comprehensive_test_framework.py`: Main testing framework for comparison
- `setup_complete_testing.sh`: Automated setup script
- `test_both_postgres.sh`: Quick verification script
- `postgres-default/functions/functions.sql`: Default implementation SQL functions
- `postgres-security-enhanced/functions/`: Enhanced implementation SQL functions