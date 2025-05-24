# Testing Guide for Digital Certification Comparison

## Testing Options Overview

### When to Use Each Test

| Test File | Purpose | When to Use | Output |
|-----------|---------|-------------|---------|
| `test_postgres_default.py` | Test only default implementation | Development, debugging default only | Basic functionality check |
| `test_postgres_certificates.py` | Test only security-enhanced implementation | Development, debugging enhanced only | Detailed security metrics |
| `test_both_postgres.sh` | Quick functionality check of both | Quick verification, CI/CD | Pass/fail status |
| `comprehensive_test_framework.py` | Academic research metrics | Thesis data collection | JSON metrics report |

### Testing Hierarchy

```
Individual Testing (Development)
├── postgres-default/test_postgres_default.py
└── postgres-security-enhanced/test_postgres_certificates.py

Quick Verification (Integration)
└── test_both_postgres.sh

Academic Research (Thesis)
└── comprehensive_test_framework.py
```

## Complete Setup & Automation

### Prerequisites
- Docker & Docker Compose
- Python 3.7+
- Basic shell tools (bash, bc)

### One-Command Setup

```bash
# Run this once on any new machine
./setup_complete_testing.sh
```

### Testing Commands

#### Quick Health Check
```bash
./test_both_postgres.sh
```

#### Individual Implementation Testing
```bash
# Test only default implementation
cd postgres-default && python3 test_postgres_default.py

# Test only security-enhanced implementation  
cd postgres-security-enhanced && python3 test_postgres_certificates.py
```

#### Academic Research Data Collection
```bash
python3 comprehensive_test_framework.py
```

## Manual Setup (if needed)

### 1. Start Containers
```bash
# Default PostgreSQL
cd postgres-default && docker-compose up -d

# Security-Enhanced PostgreSQL
cd postgres-security-enhanced && docker-compose up -d
```

### 2. Load Database Functions
```bash
# Default implementation
docker exec -i postgres-default-postgres-1 psql -U certadmin -d certificates_default < postgres-default/functions/functions.sql

# Security-enhanced implementation
docker exec -i postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates < postgres-security-enhanced/functions/functions.sql
docker exec -i postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates < postgres-security-enhanced/functions/hash-chain.sql
```

### 3. Create Test Users
```bash
# Default implementation
docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "INSERT INTO certificate_default.users (name, role) VALUES ('Test Issuer', 'issuer'), ('Test Recipient', 'verifier'), ('Test Admin', 'admin') ON CONFLICT DO NOTHING;"

# Security-enhanced implementation
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "CREATE EXTENSION IF NOT EXISTS pgcrypto;"
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "INSERT INTO certificate_system.users (name, public_key, role) VALUES ('Test Issuer', 'pk_issuer_123', 'issuer'), ('Test Recipient', 'pk_recipient_456', 'verifier'), ('Test Admin', 'pk_admin_789', 'admin') ON CONFLICT (public_key) DO NOTHING;"
```

## Understanding Test Outputs

### comprehensive_test_framework.py Output
- **JSON File**: `test_results_YYYYMMDD_HHMMSS.json`
- **Metrics**: Security, Performance, Cost, Query Performance
- **Academic Use**: Direct input for thesis analysis

### Individual Test Files Output
- **Console Output**: Real-time test results
- **Graphics**: Some tests generate charts (matplotlib)
- **Development Use**: Debugging specific implementations

## Recommended Testing Workflow

### For Development
1. Use individual test files for focused development
2. Use `test_both_postgres.sh` for integration verification

### For Thesis Research
1. Run `comprehensive_test_framework.py` for data collection
2. Use multiple runs to gather statistical significance
3. Compare JSON outputs across different configurations

## Troubleshooting

### Common Issues
1. **Containers not running**: Check with `docker-compose ps`
2. **Functions not loaded**: Re-run setup script
3. **Permission errors**: Check Docker permissions
4. **Python dependencies**: Install from requirements.txt

### Verification Commands
```bash
# Check container status
docker-compose ps

# Check database connectivity
docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "SELECT 1;"

# Check functions loaded
docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "\df certificate_default.*"
```