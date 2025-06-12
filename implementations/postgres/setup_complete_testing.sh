#!/bin/bash

echo "=== Digital Certification Testing Setup ==="
echo ""

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check prerequisites
echo "1. Checking prerequisites..."
MISSING_DEPS=false

if ! command_exists docker; then
    echo "   ❌ Docker not found. Please install Docker first."
    MISSING_DEPS=true
else
    echo "   ✅ Docker found"
fi

if ! command_exists docker-compose; then
    echo "   ❌ Docker Compose not found. Please install Docker Compose first."
    MISSING_DEPS=true
else
    echo "   ✅ Docker Compose found"
fi

if ! command_exists python3; then
    echo "   ❌ Python 3 not found. Please install Python 3 first."
    MISSING_DEPS=true
else
    echo "   ✅ Python 3 found"
fi

if ! command_exists bc; then
    echo "   ⚠️  bc not found. Performance calculations may not work."
else
    echo "   ✅ bc found"
fi

if [ "$MISSING_DEPS" = true ]; then
    echo ""
    echo "❌ Missing dependencies. Please install them and run this script again."
    exit 1
fi

echo ""
echo "2. Setting up Docker containers..."

# Stop any existing containers
echo "   - Stopping existing containers..."
cd postgres-default && docker-compose down 2>/dev/null
cd ../postgres-security-enhanced && docker-compose down 2>/dev/null
cd ..

# Start containers
echo "   - Starting default PostgreSQL container..."
cd postgres-default && docker-compose up -d
if [ $? -ne 0 ]; then
    echo "   ❌ Failed to start default PostgreSQL container"
    exit 1
fi

echo "   - Starting security-enhanced PostgreSQL container..."
cd ../postgres-security-enhanced && docker-compose up -d
if [ $? -ne 0 ]; then
    echo "   ❌ Failed to start security-enhanced PostgreSQL container"
    exit 1
fi

cd ..

# Wait for databases to be ready
echo "   - Waiting for databases to be ready..."
sleep 10

# Check if containers are running
if ! docker ps | grep -q "postgres-default-postgres-1"; then
    echo "   ❌ Default PostgreSQL container not running"
    exit 1
fi

if ! docker ps | grep -q "postgres-security-enhanced-postgres-1"; then
    echo "   ❌ Security-enhanced PostgreSQL container not running"
    exit 1
fi

echo "   ✅ Both containers are running"

echo ""
echo "3. Loading database functions..."

# Load functions for default implementation
echo "   - Loading default implementation functions..."
docker exec -i postgres-default-postgres-1 psql -U certadmin -d certificates_default < postgres-default/functions/functions.sql
if [ $? -ne 0 ]; then
    echo "   ❌ Failed to load default implementation functions"
    exit 1
fi

# Load functions for security-enhanced implementation
echo "   - Loading security-enhanced implementation functions..."
docker exec -i postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates < postgres-security-enhanced/functions/functions.sql
if [ $? -ne 0 ]; then
    echo "   ❌ Failed to load security-enhanced main functions"
    exit 1
fi

docker exec -i postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates < postgres-security-enhanced/functions/hash-chain.sql
if [ $? -ne 0 ]; then
    echo "   ❌ Failed to load hash chain functions"
    exit 1
fi

echo "   ✅ All functions loaded successfully"

echo ""
echo "4. Setting up test data..."

# Create test users for default implementation
echo "   - Creating test users for default implementation..."
docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "INSERT INTO certificate_default.users (name, role) VALUES ('Test Issuer', 'issuer'), ('Test Recipient', 'verifier'), ('Test Admin', 'admin') ON CONFLICT DO NOTHING;" >/dev/null 2>&1

# Setup security-enhanced implementation
echo "   - Setting up security-enhanced implementation..."
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "CREATE EXTENSION IF NOT EXISTS pgcrypto;" >/dev/null 2>&1

docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "INSERT INTO certificate_system.users (name, public_key, role) VALUES ('Test Issuer', 'pk_issuer_123', 'issuer'), ('Test Recipient', 'pk_recipient_456', 'verifier'), ('Test Admin', 'pk_admin_789', 'admin') ON CONFLICT (public_key) DO NOTHING;" >/dev/null 2>&1

echo "   ✅ Test data created"

echo ""
echo "5. Making scripts executable..."
chmod +x test_both_postgres.sh
chmod +x setup_complete_testing.sh
echo "   ✅ Scripts made executable"

echo ""
echo "6. Cleaning up any existing test data..."

# Clean up any existing test data from previous runs
echo "   - Cleaning default implementation..."
docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "
DELETE FROM certificate_default.certificate_log;
DELETE FROM certificate_default.certificates;
" >/dev/null 2>&1

echo "   - Cleaning security-enhanced implementation..."
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "
DELETE FROM certificate_system.certificate_history;
DELETE FROM certificate_system.hash_chain;
DELETE FROM certificate_system.certificates;
" >/dev/null 2>&1

echo "   ✅ Test data cleaned"

echo ""
echo "7. Running verification test..."
echo "   - Testing basic functionality..."

# Quick verification test
if ./test_both_postgres.sh | grep -q "=== Test Complete ==="; then
    echo "   ✅ Basic functionality test passed"
else
    echo "   ❌ Basic functionality test failed"
    echo "   Please check the output above for errors"
    exit 1
fi

echo ""
echo "🎉 Setup Complete! 🎉"
echo ""
echo "=== Available Testing Commands ==="
echo ""
echo " Quick Verification:"
echo "   ./test_both_postgres.sh"
echo ""
echo " Individual Testing:"
echo "   cd postgres-default && python3 test_postgres_default.py"
echo "   cd postgres-security-enhanced && python3 test_postgres_certificates.py"
echo ""
echo ""
echo "=== Container Status ==="
docker ps | grep postgres
echo ""