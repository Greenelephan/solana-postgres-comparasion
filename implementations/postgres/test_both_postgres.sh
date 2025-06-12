#!/bin/bash

echo "=== Testing PostgreSQL Implementations ==="
echo ""

# Test Default PostgreSQL Implementation
echo "1. Testing Default PostgreSQL Implementation..."
echo "   - Creating test certificate..."

# Create a test certificate in default implementation
TIMESTAMP=$(date +%s)
docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "
SELECT certificate_default.create_certificate(
    'test-cert-default-${TIMESTAMP}', 
    1, 
    2, 
    'abcd1234567890abcd1234567890abcd1234567890abcd1234567890abcd1234', 
    CURRENT_TIMESTAMP + INTERVAL '1 year'
);"

echo "   - Verifying certificate..."
docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "
SELECT * FROM certificate_default.verify_certificate('test-cert-default-${TIMESTAMP}');"

echo "   - Revoking certificate..."
docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "
SELECT certificate_default.revoke_certificate('test-cert-default-${TIMESTAMP}', 1);"

echo "   - Checking certificate log..."
docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "
SELECT action, action_by, old_status, new_status, action_date 
FROM certificate_default.certificate_log 
WHERE certificate_id = 'test-cert-default-${TIMESTAMP}' 
ORDER BY action_date;"

echo ""
echo "2. Testing Security-Enhanced PostgreSQL Implementation..."
echo "   - Creating test certificate..."

# Create a test certificate in security-enhanced implementation
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "
SELECT certificate_system.create_certificate(
    'test-cert-enhanced-${TIMESTAMP}', 
    1, 
    2, 
    'efgh5678901234efgh5678901234efgh5678901234efgh5678901234efgh5678', 
    CURRENT_TIMESTAMP + INTERVAL '1 year',
    'signature123456789',
    '{\"type\": \"academic\", \"institution\": \"University\"}'::jsonb
);"

echo "   - Verifying certificate..."
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "
SELECT * FROM certificate_system.verify_certificate('test-cert-enhanced-${TIMESTAMP}');"

echo "   - Checking hash chain integrity..."
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "
SELECT * FROM certificate_system.verify_hash_chain_integrity();"

echo "   - Getting certificate statistics..."
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "
SELECT * FROM certificate_system.get_certificate_stats();"

echo "   - Revoking certificate..."
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "
SELECT certificate_system.revoke_certificate('test-cert-enhanced-${TIMESTAMP}', 1);"

echo "   - Checking certificate history..."
docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "
SELECT action, action_by, previous_status, new_status, action_date 
FROM certificate_system.certificate_history 
WHERE certificate_id = 'test-cert-enhanced-${TIMESTAMP}' 
ORDER BY action_date;"

echo ""
echo "=== Performance Comparison Test ==="
echo ""

echo "3. Basic Performance Test - Creating 100 certificates..."

# Performance test for default implementation
echo "   Default Implementation:"
start_time=$(date +%s.%N)
for i in {1..100}; do
    docker exec postgres-default-postgres-1 psql -U certadmin -d certificates_default -c "
    SELECT certificate_default.create_certificate(
        'perf-test-default-$i', 
        1, 
        2, 
        'hash$i$(date +%s)', 
        CURRENT_TIMESTAMP + INTERVAL '1 year'
    );" > /dev/null 2>&1
done
end_time=$(date +%s.%N)
default_time=$(echo "$end_time - $start_time" | bc)
echo "   Time taken: ${default_time} seconds"

# Performance test for security-enhanced implementation
echo "   Security-Enhanced Implementation:"
start_time=$(date +%s.%N)
for i in {1..100}; do
    docker exec postgres-security-enhanced-postgres-1 psql -U certadmin -d certificates -c "
    SELECT certificate_system.create_certificate(
        'perf-test-enhanced-$i', 
        1, 
        2, 
        'hash$i$(date +%s)', 
        CURRENT_TIMESTAMP + INTERVAL '1 year',
        'signature$i',
        '{\"test\": true}'::jsonb
    );" > /dev/null 2>&1
done
end_time=$(date +%s.%N)
enhanced_time=$(echo "$end_time - $start_time" | bc)
echo "   Time taken: ${enhanced_time} seconds"

echo ""
echo "=== Summary ==="
echo "Default Implementation: ${default_time}s for 100 operations"
echo "Security-Enhanced Implementation: ${enhanced_time}s for 100 operations"

# Calculate performance difference
if command -v bc >/dev/null 2>&1; then
    ratio=$(echo "scale=2; $enhanced_time / $default_time" | bc)
    echo "Security overhead: ${ratio}x slower"
fi

echo ""
echo "=== Test Complete ===" 